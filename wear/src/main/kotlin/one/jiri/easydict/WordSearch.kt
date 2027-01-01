package one.jiri.easydict

import android.content.Context
import java.text.Normalizer
import one.jiri.easydict.api.AndroidSqlReader
import one.jiri.easydict.api.Dictionary
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Lookup
import one.jiri.easydict.api.NOTE_LABELS
import one.jiri.easydict.api.SqlReader
import one.jiri.easydict.api.dictionaryFile
import org.json.JSONArray
import org.json.JSONObject

data class Answer(val word: String, val language: Language, val title: String, val translations: List<String>) {
    val headword get() = title.substringBefore(" → ")
}

class WordSearch(private val reader: SqlReader) {
    private val dictionary = Dictionary(reader)

    fun answers(words: List<String>, language: Language): List<Answer> =
        words.take(5).mapNotNull { lookup(it, language, phrases = true) }
            .sortedBy { it.language != language }
            .distinctBy { it.translations.toSet() }

    private fun lookup(guess: String, expected: Language, phrases: Boolean): Answer? {
        val result = Lookup.find(dictionary, guess, expected).toJson("en")
        val language = Language.entries.first { it.iso == result.getString("from") }
        val text = Normalizer.normalize(result.getString("text"), Normalizer.Form.NFC)
        val key = dictionary.fold(text)
        val groups = result.getJSONArray("groups").objects().associateBy { it.getString("headword") }
        val best = groups.keys.firstOrNull() ?: return null
        val isHeadword = groups.keys.any { it.equals(text, ignoreCase = true) }
        val isForm = language == Language.ENGLISH || isCzechForm(text.lowercase(), key)
        // Czech "most" is not "mošt", but "zena" can only be "žena" and "sit" is not the verb list sit/sat/sat.
        val anySpelling = language == Language.ENGLISH || !isHeadword && !isForm &&
            (dictionary.fold(best) == key || groups.getValue(best).translations(language).isEmpty())
        // The search takes the base forms of "viděn" for "Vídeň", which has none of its own.
        val baseForms = if (isHeadword && !isForm) emptyList() else result.getJSONArray("baseForms").strings()
        fun spelling(word: String) = if (anySpelling) dictionary.fold(word) else word.lowercase()
        val spellings = (baseForms + text).map(::spelling)
        val matches = groups.filterKeys { spelling(it) in spellings }
        val phrase = matches.isEmpty()
        if (phrase && !phrases) return null

        val kept = if (phrase) groups.entries.take(1) else matches.entries
        val first = kept.first().key
        val bases = baseForms.mapNotNull { base ->
            matches.keys.find { it == base } ?: matches.keys.find { spelling(it) == spelling(base) }
        }.distinct().sortedBy(matches.keys::indexOf)
        val headword = when {
            guess in matches -> guess
            // But "dráže" is a form of both "draze" and "draho".
            phrase || dictionary.fold(first) == key && (bases.size == 1 || first !in bases) -> first
            bases.all { it.first().isUpperCase() } -> text.lowercase().replaceFirstChar { it.uppercase() }
            else -> text.lowercase()
        }
        // Asking for "může" again would lose the other readings of "muze".
        val word = if (headword == guess || headword.equals(text, ignoreCase = true)) headword else text
        val title = (bases - headword).let { if (it.isEmpty()) headword else "$headword → ${it.joinToString()}" }
        val translations = kept.flatMap { it.value.translations(language) }.distinct()
        if (translations.isEmpty()) return null
        return Answer(word, language, title, translations)
    }

    private fun isCzechForm(word: String, key: String) = reader.select(
        "SELECT 1 FROM cs_forms_hunspell WHERE form_key = ? AND form = ? UNION " +
            "SELECT 1 FROM cs_forms_wiktionary WHERE form_key = ? AND form = ?",
        key, word, key, word,
    ) {}.isNotEmpty()

    private fun JSONObject.translations(language: Language): List<String> {
        val irregular = NOTE_LABELS.getValue("[neprav.]").second
        return getJSONArray("entries").objects()
            .filterNot {
                val labels = it.getJSONArray("labels").strings()
                language.isVerbList(getString("headword"), it.getString("text"), irregular in labels)
            }
            .map { it.getString("text") }
    }

    fun suggestions(text: String): List<Answer> {
        val query = Normalizer.normalize(text.trim(), Normalizer.Form.NFC)
        if (query.isBlank()) return emptyList()
        val key = dictionary.fold(query)
        // Without diacritics the Czech "mám" would also be a form of "mom".
        val isCzech = Normalizer.normalize(query, Normalizer.Form.NFD).any { it in "\u0301\u030A\u030C" }
        val languages = if (isCzech) listOf(Language.CZECH) else Language.entries
        val exact = languages.mapNotNull { lookup(query, it, phrases = false) }
            .sortedBy { it.title != it.headword }
            .distinctBy { it.language }
        // One or two letters begin tens of thousands of words.
        if (key.length < 3) return exact
        val order = compareBy<Pair<Answer, Int>> { (answer, _) -> dictionary.fold(answer.word) != key }
            .thenByDescending { (_, rank) -> rank }
        val prefixes = Language.entries.flatMap { startsWith(key, it) }.sortedWith(order)
        return (exact + prefixes.map { it.first })
            .distinctBy { it.language to it.headword }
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
                "ORDER BY $column = ? DESC, ${head}_rank DESC, length($column), $column, id LIMIT 300",
            key, key + "\uDBFF\uDFFF", key,
        ) { row ->
            val word = row.text(0)!!
            val translation = row.text(2)!!
            if (language.isVerbList(word, translation, "[neprav.]" in row.text(4).orEmpty())) null
            else Match(word, row.int(1), translation, row.int(3))
        }
        return rows.filterNotNull().groupBy { it.word }.map { (word, entries) ->
            val translations = entries.sortedByDescending { it.translationRank }.map { it.translation }.distinct()
            Answer(word, language, word, translations) to entries.first().rank
        }
    }

    /** The forms of an irregular verb, such as go/went/gone, stand on the Czech side. */
    private fun Language.isVerbList(headword: String, translation: String, irregular: Boolean) =
        irregular && (if (this == Language.ENGLISH) translation else headword).count { it == '/' } >= 2
}

internal fun JSONArray.objects() = List(length(), ::getJSONObject)
internal fun JSONArray.strings() = List(length(), ::getString)

object Words {
    private var search: WordSearch? = null

    @Synchronized
    fun open(context: Context): WordSearch =
        search ?: WordSearch(AndroidSqlReader(dictionaryFile(context))).also { search = it }

    /** Null when the dictionary is not being copied. */
    fun progress(context: Context): Float? {
        val databases = context.getDatabasePath("any").parentFile
        val copy = databases?.listFiles { file -> file.extension == "partial" }?.firstOrNull() ?: return null
        val size = context.assets.open("flutter_assets/assets/dictionary/easydict.sqlite").use { it.available() }
        return copy.length().toFloat() / size
    }
}
