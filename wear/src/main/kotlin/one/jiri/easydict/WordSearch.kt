package one.jiri.easydict

import android.content.Context
import java.io.File
import java.text.Normalizer
import one.jiri.easydict.api.AndroidSqlReader
import one.jiri.easydict.api.Dictionary
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Lookup
import one.jiri.easydict.api.NOTE_LABELS
import one.jiri.easydict.api.SqlReader
import one.jiri.easydict.api.dictionaryFile
import org.json.JSONArray

data class Answer(val word: String, val language: Language, val title: String, val translations: List<String>)

class WordSearch(private val reader: SqlReader) {
    private val dictionary = Dictionary(reader)

    fun answers(words: List<String>, language: Language): List<Answer> =
        words.take(5).mapNotNull { lookup(it, language) }
            .sortedBy { it.language != language }
            .distinctBy { it.translations.toSet() }

    private fun lookup(guess: String, expected: Language?): Answer? {
        val result = Lookup.find(dictionary, guess, expected).toJson("en")
        val language = Language.entries.first { it.iso == result.getString("from") }
        val text = Normalizer.normalize(result.getString("text"), Normalizer.Form.NFC)
        val key = dictionary.fold(text)
        val keys = result.getJSONArray("baseForms").strings().map(dictionary::fold) + key
        val groups = result.getJSONArray("groups").objects().associateBy { it.getString("headword") }
        val matches = groups.filterKeys { dictionary.fold(it) in keys }
        val phrase = matches.isEmpty()
        if (groups.isEmpty() || phrase && expected == null) return null

        val kept = if (phrase) groups.entries.take(1) else matches.entries
        val first = kept.first().key
        val headword = when {
            guess in matches -> guess
            phrase || dictionary.fold(first) == key -> first
            first.first().isUpperCase() -> text.lowercase().replaceFirstChar { it.uppercase() }
            else -> text.lowercase()
        }
        // Asking for "může" again would lose the other readings of "muze".
        val word = if (headword == guess || headword.equals(text, ignoreCase = true)) headword else text
        val bases = matches.keys.filter { dictionary.fold(it) != key }.distinctBy(dictionary::fold)
        val title = if (bases.isEmpty()) headword else "$headword → ${bases.joinToString()}"
        val irregular = NOTE_LABELS.getValue("[neprav.]").second
        val translations = kept.flatMap { (head, group) ->
            group.getJSONArray("entries").objects().mapNotNull { entry ->
                val translation = entry.getString("text")
                val list = language.isVerbList(head, translation)
                if (list && irregular in entry.getJSONArray("labels").strings()) null else translation
            }
        }.distinct()
        if (translations.isEmpty()) return null
        return Answer(word, language, title, translations)
    }

    fun suggestions(text: String): List<Answer> {
        val query = Normalizer.normalize(text.trim(), Normalizer.Form.NFC)
        if (query.isBlank()) return emptyList()
        val key = dictionary.fold(query)
        val exact = lookup(query, null)
        val order = compareBy<Pair<Answer, Int>> { (answer, _) -> dictionary.fold(answer.word) != key }
            .thenByDescending { (_, rank) -> rank }
        val prefixes = Language.entries.flatMap { startsWith(key, it) }.sortedWith(order)
        return (listOfNotNull(exact) + prefixes.map { it.first })
            .distinctBy { it.language to it.title.substringBefore(" → ") }
            .take(20)
    }

    private class Match(val word: String, val rank: Int, val translation: String, val translationRank: Int)

    private fun startsWith(key: String, language: Language): List<Pair<Answer, Int>> {
        val head = language.column
        val other = language.other.column
        val column = "${head}_key"
        val rows = reader.select(
            "SELECT $head, ${head}_rank, $other, ${other}_rank, notes FROM entries " +
                "WHERE $column >= ? AND $column < ? " +
                "ORDER BY $column = ? DESC, ${head}_rank DESC, length($column), $column, id LIMIT 301",
            key, key + "\uDBFF\uDFFF", key,
        ) { row ->
            val word = row.text(0)!!
            val translation = row.text(2)!!
            if (language.isVerbList(word, translation) && "[neprav.]" in row.text(4).orEmpty()) null
            else Match(word, row.int(1), translation, row.int(3))
        }
        return rows.take(300).filterNotNull().groupBy { it.word }.map { (word, entries) ->
            val translations = entries.sortedByDescending { it.translationRank }.map { it.translation }.distinct()
            Answer(word, language, word, translations) to entries.first().rank
        }
    }

    private fun Language.isVerbList(headword: String, translation: String): Boolean {
        val czech = if (this == Language.ENGLISH) translation else headword
        return czech.count { it == '/' } >= 2
    }

    private fun JSONArray.objects() = List(length(), ::getJSONObject)
    private fun JSONArray.strings() = List(length(), ::getString)
}

object Words {
    private const val ASSETS = "flutter_assets/assets/dictionary"

    @Volatile
    private var search: WordSearch? = null

    @Synchronized
    fun open(context: Context): WordSearch =
        search ?: WordSearch(AndroidSqlReader(dictionaryFile(context))).also { search = it }

    fun progress(context: Context): Float {
        if (search != null) return 1f
        val checksum = context.assets.open("$ASSETS/easydict.sha256").bufferedReader().use { it.readText() }
        val target = context.getDatabasePath("easydict-${checksum.take(16)}.sqlite")
        if (target.exists()) return 1f
        val copied = File("${target.path}.api.partial").length()
        if (copied == 0L) return 0f
        val size = context.assets.open("$ASSETS/easydict.sqlite").use { it.available() }
        return (copied.toFloat() / size).coerceIn(0f, 1f)
    }
}
