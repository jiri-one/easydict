package one.jiri.easydict.api

import java.text.Normalizer
import java.util.Locale
import org.json.JSONArray
import org.json.JSONObject

enum class Language(val code: Int, val iso: String, val column: String) {
    ENGLISH(0, "en", "eng"),
    CZECH(1, "cs", "cze");

    val other get() = if (this == ENGLISH) CZECH else ENGLISH
}

/** Android's own SQLite in the app, JDBC in the tests. */
interface SqlReader {
    /** Every argument is bound as text, so numbers belong to [sql] itself. */
    fun <T> select(sql: String, vararg arguments: String, read: (Row) -> T): List<T>

    interface Row {
        fun text(column: Int): String?
        fun int(column: Int): Int
    }
}

class Entry(
    val id: Int,
    val headword: String,
    val headKey: String,
    val translation: String,
    val notes: String?,
    val special: String?,
    val headRank: Int,
    val translationRank: Int,
) {
    fun isSpelled(word: String?) = word == null || word in headword.lowercase(Locale.ROOT)
}

class SearchResult(
    val groups: List<Pair<String, List<Entry>>>,
    val baseForms: List<String>,
    val truncated: Boolean,
)

/** Android callers need the whole-word search of SqlDictionary without starting Flutter. */
class Dictionary(private val db: SqlReader) {
    private val foldMap: Map<Int, String>
    private val negationPrefixes: List<String>

    init {
        val meta = db.select(
            "SELECT key, value FROM meta WHERE key IN ('schema_version', 'fold_map', 'negation_prefixes')",
        ) { it.text(0) to it.text(1) }.toMap()
        check(meta["schema_version"] == "2") { "Unsupported dictionary schema ${meta["schema_version"]}" }
        val folds = JSONObject(meta.getValue("fold_map")!!)
        foldMap = folds.keys().asSequence().associate { it.codePointAt(0) to folds.getString(it) }
        val prefixes = JSONArray(meta.getValue("negation_prefixes")!!)
        negationPrefixes = List(prefixes.length(), prefixes::getString)
    }

    fun fold(text: String): String {
        val lower = text.lowercase(Locale.ROOT)
        if (lower.all { it.code < 0x80 }) return lower
        return buildString(lower.length) {
            lower.codePoints().forEach { char -> foldMap[char]?.let(::append) ?: appendCodePoint(char) }
        }
    }

    fun search(query: String, language: Language): SearchResult {
        val text = composeCzech(query.replace(UNSAFE_CHARACTERS, " ")).trim()
        val key = fold(text)
        val tokens = words(key)
        if (tokens.isEmpty()) return SearchResult(emptyList(), emptyList(), false)

        val whole = wholeWord(tokens, key, language)
        // Only the row limit can hide matches at the start of a headword.
        val direct = if (whole.more) whole.entries + startsWithWords(tokens, key, language) else whole.entries
        var truncated = whole.more

        val lowerText = text.lowercase(Locale.ROOT)
        val (spelling, czechLemmas) =
            if (language == Language.CZECH && tokens.size == 1) czechBaseForms(lowerText, tokens.single())
            else null to emptyList()
        // SQL puts the highest-ranked exact match first.
        val headwordRank = direct.takeWhile { it.headKey == key }.firstOrNull { it.isSpelled(spelling) }?.headRank
        val lemmas = when (language) {
            Language.ENGLISH -> englishBaseForms(lowerText, key, tokens.size, isUnknown = headwordRank == null)
            Language.CZECH -> czechLemmas
        }
        val baseForms = mutableListOf<String>()
        val viaBaseForm = mutableListOf<Entry>()
        for (lemma in lemmas) {
            if (lemma == lowerText) continue
            val lemmaKey = fold(lemma)
            val found = wholeWord(words(lemmaKey), lemmaKey, language)
            val lemmaWords = words(lemma)
            val entries = found.entries.filter {
                containsPhrase(words(it.headword.lowercase(Locale.ROOT)), lemmaWords)
            }.ifEmpty { found.entries }
            if (entries.isEmpty()) continue
            if (headwordRank != null && entries.first().headRank < headwordRank - RARER_BASE_FORM) continue
            baseForms += lemma
            truncated = truncated or found.more
            viaBaseForm += entries
        }
        return SearchResult(rankAndGroup(lowerText, spelling, key, direct, viaBaseForm, baseForms), baseForms, truncated)
    }

    private class Matches(val entries: List<Entry>, val more: Boolean)

    private fun limited(entries: List<Entry>) =
        if (entries.size > ROW_LIMIT) Matches(entries.take(ROW_LIMIT), more = true)
        else Matches(entries, more = false)

    private fun columns(language: Language) = with(language) {
        "e.id, e.$column, e.${column}_key, e.${other.column}, e.notes, e.special, e.${column}_rank, e.${other.column}_rank"
    }

    private fun entries(sql: String, vararg arguments: String): List<Entry> =
        db.select(sql, *arguments) { row ->
            Entry(
                id = row.int(0),
                headword = row.text(1)!!,
                headKey = row.text(2)!!,
                translation = row.text(3)!!,
                notes = row.text(4),
                special = row.text(5),
                headRank = row.int(6),
                translationRank = row.int(7),
            )
        }

    private fun order(language: Language, limit: Int, offset: Int = 0): String {
        val column = "e.${language.column}_key"
        return "ORDER BY $column = ? DESC, e.${language.column}_rank DESC, " +
            "length($column), $column, e.id LIMIT $limit OFFSET $offset"
    }

    private fun startsWithWords(tokens: List<String>, key: String, language: Language): List<Entry> {
        val column = "e.${language.column}_key"
        val length = key.codePointCount(0, key.length)
        val found = entries(
            "SELECT ${columns(language)} FROM entries e WHERE $column >= ? AND $column < ? " +
                "AND (length($column) = $length OR substr($column, $length + 1, 1) NOT GLOB '[a-z0-9]') " +
                order(language, ROW_LIMIT + 1),
            key, key + LAST_CHARACTER, key,
        )
        return found.filter { words(it.headKey).take(tokens.size) == tokens }.take(ROW_LIMIT)
    }

    private fun wholeWord(tokens: List<String>, key: String, language: Language): Matches {
        val column = "e.${language.column}_key"
        val candidates = "SELECT ${columns(language)} FROM words w JOIN entries e ON e.id = w.entry_id " +
            "WHERE w.lang = ${language.code} AND w.word = ?"
        if (tokens.size == 1) {
            return limited(entries("$candidates ${order(language, ROW_LIMIT + 1)}", tokens.single(), key))
        }
        val counts = tokens.distinct().associateWith { token ->
            db.select("SELECT count(*) FROM words WHERE lang = ${language.code} AND word = ?", token) { it.int(0) }.single()
        }
        val rarest = counts.minBy { it.value }
        if (rarest.value == 0) return Matches(emptyList(), more = false)
        val pattern = tokens.joinToString("%", "%", "%")
        val matches = mutableListOf<Entry>()
        var offset = 0
        do {
            val page = entries(
                "$candidates AND $column LIKE ? ${order(language, PAGE, offset)}",
                rarest.key, pattern, key,
            )
            matches += page.filter { containsPhrase(words(it.headKey), tokens) }
            offset += PAGE
        } while (page.size == PAGE && matches.size <= ROW_LIMIT)
        return limited(matches)
    }

    private fun englishBaseForms(text: String, key: String, wordCount: Int, isUnknown: Boolean): List<String> {
        val lemmas = englishLemmas(key, unusual = isUnknown)
        if (lemmas.isNotEmpty() || wordCount == 1) return lemmas
        CONTRACTION.matchEntire(text)?.let { match ->
            val word = IRREGULAR_CONTRACTIONS[text] ?: match.groupValues[1]
            return listOf(word) + englishLemmas(fold(word))
        }
        if (wordCount > 4) return emptyList()
        var phrases = listOf("")
        var end = 0
        for (match in WORD.findAll(key)) {
            val word = match.value
            val variants = listOf(word) + englishLemmas(word).map(::fold)
            val separator = key.substring(end, match.range.first)
            phrases = phrases.flatMap { phrase -> variants.map { "$phrase$separator$it" } }
            end = match.range.last + 1
        }
        if (phrases.singleOrNull() == key) return emptyList()
        val known = db.select(
            "SELECT DISTINCT eng_key FROM entries WHERE eng_key IN (${phrases.joinToString { "?" }})",
            *phrases.toTypedArray(),
        ) { it.text(0)!! }
        return phrases.filter(known::contains)
    }

    private fun englishLemmas(form: String, unusual: Boolean = false): List<String> =
        db.select("SELECT lemma FROM en_forms WHERE form_key = ? AND unusual <= ${if (unusual) 1 else 0}", form) { it.text(0)!! }

    /** Also the word itself if it is known with its diacritics, which tell "nové" (new) from "nově" (newly). */
    private fun czechBaseForms(text: String, key: String): Pair<String?, List<String>> {
        val word = words(text).singleOrNull()
        if (word != null) {
            val lemmas = czechBaseFormsMatching(key, word) ?: return word to emptyList()
            if (lemmas.isNotEmpty()) return word to lemmas
        }
        return null to czechBaseFormsMatching(key, null).orEmpty()
    }

    /** Null when the word is a base form itself. */
    private fun czechBaseFormsMatching(key: String, exact: String?): List<String>? {
        czechLemmas(key, exact).let { if (it.isNotEmpty()) return it }
        val word = czechWord(key, exact)
        if (word != null && (exact == null || word == exact)) return null
        for (prefix in negationPrefixes) {
            if (key.length <= prefix.length + 1 || !key.startsWith(prefix) || exact?.startsWith(prefix) == false) continue
            val restKey = key.substring(prefix.length)
            val restExact = exact?.substring(prefix.length)
            czechLemmas(restKey, restExact).let { if (it.isNotEmpty()) return it }
            val rest = czechWord(restKey, restExact)
            if (rest != null && (restExact == null || rest == restExact)) return listOf(rest)
        }
        return emptyList()
    }

    private fun czechLemmas(key: String, exact: String?): List<String> =
        db.select(
            "SELECT form, lemma FROM cs_forms_hunspell WHERE form_key = ? " +
                "UNION SELECT form, lemma FROM cs_forms_wiktionary WHERE form_key = ?",
            key, key,
        ) { it.text(0)!! to it.text(1)!! }
            .filter { (form, _) -> exact == null || form == exact }
            .map { (_, lemma) -> lemma }
            .distinct()

    private fun czechWord(key: String, exact: String?): String? {
        val entries = "SELECT e.cze FROM words w JOIN entries e ON e.id = w.entry_id WHERE w.lang = 1 AND w.word = ?"
        fun words(row: SqlReader.Row) = words(row.text(0)!!.lowercase(Locale.ROOT))
        if (exact != null) {
            val rows = db.select("$entries AND instr(e.cze, ?) > 0 LIMIT 20", key, exact, read = ::words)
            if (rows.any { exact in it }) return exact
        }
        return db.select("$entries LIMIT 20", key, read = ::words).flatten().firstOrNull { fold(it) == key }
    }

    private class Score(val tier: Int, val exact: Int, val entry: Entry) : Comparable<Score> {
        override fun compareTo(other: Score) = ORDER.compare(this, other)

        companion object {
            private val ORDER = compareBy<Score> { it.tier }
                .thenBy { it.exact }
                .thenByDescending { it.entry.headRank }
                .thenBy { it.entry.headKey.length }
                .thenBy { it.entry.headKey }
                .thenByDescending { it.entry.translationRank }
                .thenBy { it.entry.id }
        }
    }

    private fun rankAndGroup(
        lowerText: String,
        spelling: String?,
        key: String,
        direct: List<Entry>,
        viaBaseForm: List<Entry>,
        baseForms: List<String>,
    ): List<Pair<String, List<Entry>>> {
        val baseKeys = baseForms.map(::fold)
        val scored = HashMap<Int, Score>()

        fun add(entry: Entry, fromBaseForm: Boolean) {
            val headKey = entry.headKey
            val tier = when {
                fromBaseForm -> if (headKey in baseKeys) 1 else 4
                !entry.isSpelled(spelling) -> 6
                headKey == key -> 0
                headKey.startsWith(key) -> 2
                else -> 3
            }
            val lowerHead = entry.headword.lowercase(Locale.ROOT)
            val score = Score(tier, if (lowerHead == lowerText || lowerHead in baseForms) 0 else 1, entry)
            val previous = scored[entry.id]
            if (previous == null || score < previous) scored[entry.id] = score
        }

        direct.forEach { add(it, fromBaseForm = false) }
        viaBaseForm.forEach { add(it, fromBaseForm = true) }
        return scored.values.sorted().groupBy({ it.entry.headword }, { it.entry }).toList()
    }

    companion object {
        private const val ROW_LIMIT = 300
        private const val PAGE = 2000
        private const val RARER_BASE_FORM = 150
        private const val LAST_CHARACTER = "\uDBFF\uDFFF"

        private val UNSAFE_CHARACTERS = Regex("[\\u0000-\\u001F\\u007F]")
        private val WORD = Regex("[\\p{L}\\p{N}]+")
        private val DECOMPOSED = Regex("[A-Za-z][\\u0301\\u030A\\u030C]")
        private const val COMPOSED = "áéíóúýÁÉÍÓÚÝůŮčďěňřšťžČĎĚŇŘŠŤŽ"
        private val CONTRACTION = Regex("(.+?)(?:n't|'(?:s|d|m|ll|re|ve))")
        private val IRREGULAR_CONTRACTIONS =
            mapOf("ain't" to "be", "can't" to "can", "shan't" to "shall", "won't" to "will")

        private fun composeCzech(text: String) = text.replace(DECOMPOSED) { match ->
            Normalizer.normalize(match.value, Normalizer.Form.NFC).takeIf { it in COMPOSED } ?: match.value
        }

        fun words(text: String): List<String> = WORD.findAll(text).map { it.value }.toList()

        private fun containsPhrase(haystack: List<String>, phrase: List<String>) =
            (0..haystack.size - phrase.size).any { start -> phrase.indices.all { haystack[start + it] == phrase[it] } }
    }
}
