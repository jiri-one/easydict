package one.jiri.easydict

import android.database.sqlite.SQLiteDatabase
import java.io.File
import one.jiri.easydict.api.AndroidSqlReader
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class WordSearchTest {
    private val database = RuntimeEnvironment.getApplication().getDatabasePath("words.sqlite")
    private val search by lazy { WordSearch(AndroidSqlReader(database)) }

    @Before
    fun copyTheTestDictionary() {
        File(requireNotNull(System.getenv("LOOKUP_DATABASE"))).copyTo(database)
    }

    private fun insert(vararg statements: String) =
        SQLiteDatabase.openDatabase(database.path, null, SQLiteDatabase.OPEN_READWRITE).use { statements.forEach(it::execSQL) }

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
    fun tellsCzechWordsApartByTheirDiacritics() {
        insert(
            "INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank) VALUES " +
                "('house','dům','house','dum',1,500)," +
                "('home','domů','home','domu',1,500)," +
                "('master','pán','master','pan',1,400)," +
                "('sew','šít','sew','sit',1,400)," +
                "('net','síť','net','sit',1,500)," +
                "('seen','viděn','seen','viden',1,100)," +
                "('see','vidět','see','videt',1,500)," +
                "('Vienna','Vídeň','vienna','viden',1,300)," +
                "('costly','draze','costly','draze',1,300)," +
                "('dear','draho','dear','draho',1,200)," +
                "('before','dříve','before','drive',1,300)",
            "INSERT OR IGNORE INTO words SELECT 1, cze_key, id FROM entries WHERE instr(cze, ' ') = 0",
            "INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank,notes) VALUES " +
                "('drive','drive/drove/driven','drive','drive/drove/driven',1,1,'v: [neprav.]')," +
                "('MHDC','My Hard Drive Crashed','mhdc','my hard drive crashed',1,1,NULL)",
            "INSERT INTO words SELECT 1, 'drive', id FROM entries WHERE cze LIKE '%drive%'",
            "INSERT INTO cs_forms_wiktionary VALUES " +
                "('domu','domu','dům'),('pani','páni','pan'),('pani','páni','pán'),('sit','šit','šít')," +
                "('viden','viděn','vidět'),('draze','dráže','draze'),('draze','dráže','draho')",
        )
        fun answer(word: String, language: Language = CZECH) =
            search.answers(listOf(word), language).single().let { it.title to it.translations }
        assertEquals("byt" to listOf("flat"), answer("byt"))
        assertEquals("být" to listOf("be"), answer("Být"))
        assertEquals("domu → dům" to listOf("house"), answer("domu"))
        assertEquals("páni → pan, pán" to listOf("Mr", "Mr.", "master"), answer("páni"))
        assertEquals("šít" to listOf("sew"), answer("šit"))
        assertEquals("šít" to listOf("sew", "net"), answer("sit"))
        assertEquals("dříve" to listOf("before"), answer("drive"))
        assertEquals("Vídeň" to listOf("Vienna"), answer("Vídeň"))
        assertEquals("viděn → vidět" to listOf("seen", "see"), answer("viděn"))
        assertEquals("dráže → draze, draho" to listOf("costly", "dear"), answer("dráže"))
        assertEquals("resume" to listOf("obnovit", "životopis"), answer("resume", ENGLISH))
        assertEquals(listOf("byt", "být"), search.suggestions("byt").map { it.title })
    }

    @Test
    fun excludesVerbListsButKeepsIrregularVerbsAndOtherSlashes() {
        insert(
            "INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank,notes) VALUES " +
                "('go','go/went/gone','go','go/went/gone',600,400,'v: [neprav.]')," +
                "('go','a/b/c','go','a/b/c',600,1,NULL)," +
                "('go','jít','go','jit',600,1,'v:')," +
                "('Go','hra','go','hra',400,0,'n:')," +
                "('gobble','gobble/x/y','gobble','gobble/x/y',600,400,'v: [neprav.]')," +
                "('gobble','hltat','gobble','hltat',600,1,'v:')",
            "INSERT OR IGNORE INTO words SELECT 0, 'go', id FROM entries WHERE eng_key = 'go'",
        )
        val went = Answer("went", ENGLISH, "went → go", listOf("jít", "a/b/c", "hra"))
        assertEquals(went, search.answers(listOf("went"), ENGLISH).single())
        assertEquals(Answer("gobble", ENGLISH, "gobble", listOf("hltat")), search.suggestions("gob").single())
    }

    @Test
    fun suggestsFormsAndDistinctHeadwordsThatOpenInTheirOwnLanguage() {
        assertTrue(search.suggestions(" \t ").isEmpty())
        assertTrue(search.suggestions("ta").isEmpty())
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
    fun suggestsAWordKnownInBothLanguagesTwiceHeadwordsFirst() {
        assertEquals(listOf("led", "led → lead"), search.suggestions("led").map { it.title })
        assertEquals(listOf("led"), search.suggestions("léd").map { it.title })
        assertEquals(listOf("led", "lëd → lead"), search.suggestions("lëd").map { it.title })
        insert(
            "INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank) VALUES " +
                "('PSA','rozbor','psa','rozbor',1,1),('WYTYSYDG','you didn''t get','wytysydg','you didn''t get',1,1)",
            "INSERT INTO words SELECT 0, 'psa', id FROM entries WHERE eng = 'PSA'",
            "INSERT INTO words SELECT 1, 'didn', id FROM entries WHERE eng = 'WYTYSYDG'",
            "INSERT INTO words SELECT 1, 't', id FROM entries WHERE eng = 'WYTYSYDG'",
        )
        assertEquals(listOf("PSA", "psa → pes"), search.suggestions("psa").map { it.title })
        for (apostrophe in "'’\u02BC") {
            assertEquals("didn't → do, did", search.suggestions("didn${apostrophe}t").single().title)
        }
    }

    @Test
    fun ranksBothLanguagesTogetherAfterExactWordsAndRanksTheirTranslations() {
        insert(
            "INSERT INTO entries (eng,cze,eng_key,cze_key,eng_rank,cze_rank) VALUES " +
                "('cat','kočka','cat','kocka',200,100)," +
                "('cat','kocour','cat','kocour',200,500)," +
                "('catch','chytit','catch','chytit',400,300)," +
                "('catch','chytat','catch','chytat',400,500)," +
                "('chat','cat','chat','cat',200,50)," +
                "('chat','catovat','chat','catovat',200,600)," +
                "('Prague','Praha','prague','praha',500,600)",
            "INSERT INTO words SELECT 0, 'cat', id FROM entries WHERE eng = 'cat'",
            "INSERT INTO words SELECT 1, 'praha', id FROM entries WHERE cze = 'Praha'",
            "INSERT INTO cs_forms_wiktionary VALUES ('prahy','prahy','praha')",
        )
        assertEquals("Prahy → Praha", search.answers(listOf("prahy"), CZECH).single().title)
        assertEquals(
            listOf(
                Answer("cat", ENGLISH, "cat", listOf("kocour", "kočka")),
                Answer("cat", CZECH, "cat", listOf("chat")),
                Answer("catovat", CZECH, "catovat", listOf("chat")),
                Answer("catch", ENGLISH, "catch", listOf("chytat", "chytit")),
            ),
            search.suggestions("cat"),
        )
    }
}
