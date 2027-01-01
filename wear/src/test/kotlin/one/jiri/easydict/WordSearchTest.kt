package one.jiri.easydict

import java.sql.DriverManager
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import one.jiri.easydict.api.SqlReader
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.sqlite.SQLiteConnection

class WordSearchTest {
    private val connection = DriverManager.getConnection("jdbc:sqlite::memory:") as SQLiteConnection
    private val search: WordSearch

    init {
        connection.database.restore("main", requireNotNull(System.getenv("LOOKUP_DATABASE")), null)
        search = WordSearch(object : SqlReader {
            override fun <T> select(sql: String, vararg arguments: String, read: (SqlReader.Row) -> T): List<T> =
                connection.prepareStatement(sql).use { statement ->
                    arguments.forEachIndexed { index, value -> statement.setString(index + 1, value) }
                    statement.executeQuery().use { rows ->
                        val row = object : SqlReader.Row {
                            override fun text(column: Int): String? = rows.getString(column + 1)
                            override fun int(column: Int) = rows.getInt(column + 1)
                        }
                        buildList { while (rows.next()) add(read(row)) }
                    }
                }
        })
    }

    @After
    fun close() = connection.close()

    @Test
    fun keepsTheWordAndItsFormsInLookupOrder() {
        val answers = search.answers(listOf("“Whispered,”", "LEAVES", "Gave  up.", "wrong guess"), ENGLISH)
        assertEquals(
            listOf(
                Answer("whispered", ENGLISH, "whispered → whisper", listOf("šeptal", "šepot", "šeptat")),
                Answer("leaves", ENGLISH, "leaves → leave, leaf", listOf("odejít", "list")),
                Answer("gave up", ENGLISH, "gave up → give up", listOf("vzdát se")),
            ),
            answers,
        )
        assertEquals(60, search.answers(listOf("set"), ENGLISH).single().translations.size)
        assertTrue(search.answers(listOf("…", "nothing here"), CZECH).isEmpty())
    }

    @Test
    fun prefersTheAskedLanguageAndKeepsTheFirstOfEqualTranslationSets() {
        assertEquals(
            listOf(
                Answer("Polish", ENGLISH, "Polish", listOf("polský", "leštit")),
                Answer("went", ENGLISH, "went → go", listOf("jít")),
                Answer("žena", CZECH, "žena", listOf("woman")),
            ),
            search.answers(listOf("žena", "Polish", "polish", "Went.", "go"), ENGLISH),
        )
    }

    @Test
    fun usesAPhraseOnlyAsALastResortForDictation() {
        val phrase = Answer("take care of", ENGLISH, "take care of", listOf("starat se o"))
        assertEquals(listOf(phrase.copy(word = "care")), search.answers(listOf("care"), ENGLISH))
        assertTrue(search.suggestions("care").isEmpty())
        assertEquals(listOf(phrase), search.suggestions("take care of"))
    }

    @Test
    fun keepsTheQueryWhenRestoringDiacriticsWouldChangeTheAnswer() {
        val suggestion = search.suggestions("nove").single()
        assertEquals(Answer("nove", CZECH, "nově → nový", listOf("newly", "new")), suggestion)
        assertEquals(listOf(suggestion), search.answers(listOf(suggestion.word), suggestion.language))
    }

    @Test
    fun excludesVerbListsButKeepsIrregularVerbsAndOtherSlashes() {
        connection.createStatement().use { sql ->
            sql.execute("INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank,notes) VALUES " +
                "('go','go/went/gone','go','go/went/gone',600,400,'v: [neprav.]')," +
                "('go','a/b/c','go','a/b/c',600,1,NULL)," +
                "('go','jít','go','jit',600,1,'v:')," +
                "('Go','hra','go','hra',400,0,'n:')")
            sql.execute("INSERT OR IGNORE INTO words SELECT 0, 'go', id FROM entries WHERE eng_key = 'go'")
        }
        val went = Answer("went", ENGLISH, "went → go", listOf("jít", "a/b/c", "hra"))
        assertEquals(went, search.answers(listOf("went"), ENGLISH).single())
        assertEquals(listOf("jít", "a/b/c"), search.suggestions("g").first { it.word == "go" }.translations)
    }

    @Test
    fun suggestsFormsAndDistinctHeadwordsThatOpenInTheirOwnLanguage() {
        assertTrue(search.suggestions(" \t ").isEmpty())
        assertEquals(Answer("psa", CZECH, "psa → pes", listOf("dog")), search.suggestions(" PSA ").first())
        assertEquals("pes", search.suggestions("pes").first().word)
        assertEquals(20, search.suggestions("sada").size)
        val suggestions = search.suggestions("tak")
        assertEquals(1, suggestions.count { it.word == "take" })
        assertTrue(suggestions.any { it.word == "také" && it.language == CZECH })
        for (suggestion in suggestions) {
            assertEquals(suggestion.word, search.answers(listOf(suggestion.word), suggestion.language).single().word)
        }
    }

    @Test
    fun ranksBothLanguagesTogetherAfterExactWordsAndRanksTheirTranslations() {
        connection.createStatement().use { sql ->
            sql.execute("INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank) VALUES " +
                "('cat','kočka','cat','kocka',200,100)," +
                "('cat','kocour','cat','kocour',200,500)," +
                "('catch','chytit','catch','chytit',400,300)," +
                "('chat','cat','chat','cat',200,50)," +
                "('chat','catovat','chat','catovat',200,600)," +
                "('Prague','Praha','prague','praha',500,600)")
            sql.execute("INSERT INTO words SELECT 0, 'cat', id FROM entries WHERE eng = 'cat'")
            sql.execute("INSERT INTO words SELECT 1, 'praha', id FROM entries WHERE cze = 'Praha'")
            sql.execute("INSERT INTO cs_forms_wiktionary VALUES ('prahy','prahy','praha')")
        }
        assertEquals(listOf("kocour", "kočka"), search.suggestions("ca").first { it.word == "cat" }.translations)
        assertEquals("Prahy → Praha", search.answers(listOf("prahy"), CZECH).single().title)
        assertEquals(
            listOf(
                Answer("cat", ENGLISH, "cat", listOf("kocour", "kočka")),
                Answer("cat", CZECH, "cat", listOf("chat")),
                Answer("catovat", CZECH, "catovat", listOf("chat")),
                Answer("catch", ENGLISH, "catch", listOf("chytit")),
            ),
            search.suggestions("cat"),
        )
    }
}
