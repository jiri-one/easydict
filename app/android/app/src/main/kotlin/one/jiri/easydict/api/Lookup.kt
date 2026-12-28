package one.jiri.easydict.api

import org.json.JSONArray
import org.json.JSONObject

/** The same answer as Lookup in lib/data/lookup.dart; test/fixtures/lookup checks both. */
class Lookup private constructor(
    private val text: String,
    private val language: Language,
    private val result: SearchResult,
) {
    fun toJson(locale: String): JSONObject {
        // "Polish" and "polish" are two headwords.
        val groups = result.groups.sortedBy { (headword, _) -> headword != text }
        val shown = JSONArray()
        var left = MAX_ENTRIES
        for ((headword, entries) in groups) {
            if (left == 0) break
            val answers = JSONArray()
            for (entry in entries.take(left)) {
                answers.put(
                    JSONObject()
                        .put("text", entry.translation)
                        .put("labels", JSONArray(labels(entry.notes, locale)))
                        .putOpt("note", entry.special),
                )
            }
            left -= answers.length()
            shown.put(JSONObject().put("headword", headword).put("entries", answers))
        }
        return JSONObject()
            .put("text", text)
            .put("from", language.iso)
            .put("to", language.other.iso)
            .put("baseForms", JSONArray(result.baseForms))
            .put("groups", shown)
            .put("truncated", result.truncated || groups.sumOf { it.second.size } > MAX_ENTRIES)
    }

    companion object {
        private const val MAX_ENTRIES = 60

        private val HIDDEN = Regex("[\\u00AD\\u200B-\\u200F\\u2060\\uFEFF]")
        private val APOSTROPHES = Regex("[\\u2018\\u2019\\u02BC\\u2032\\u00B4`]")
        private val HYPHENS = Regex("[\\u2010\\u2011]")
        private val SPACES = Regex("[\\s\\u000B\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]+")
        private val EDGES = Regex("^[^\\p{L}\\p{N}]+|[^\\p{L}\\p{N}\\p{M}]+$")
        private const val CZECH_LETTERS = "ěščřžýáíéůúňťďĚŠČŘŽÝÁÍÉŮÚŇŤĎ\u030C\u0301\u030A"

        private val LABEL = Regex("\\[[^\\]]*\\]|\\([^)]*\\)|\\S+")
        private val PRIORITY = Regex("[+-]?[0-9]+")

        fun find(dictionary: Dictionary, text: String, expected: Language?): Lookup {
            val selected = text.replace(HIDDEN, "").replace(APOSTROPHES, "'").replace(HYPHENS, "-").replace(SPACES, " ").trim()
            val word = selected.replace(EDGES, "")
            val first = expected ?: if (word.any { it in CZECH_LETTERS }) Language.CZECH else Language.ENGLISH
            val lookups = mutableListOf<Lookup>()
            for (language in listOf(first, first.other)) {
                val result = dictionary.search(word, language)
                val found = result.groups.isNotEmpty()
                val isWhole = result.groups.any { (headword, _) -> headword == selected }
                val isHeadword = isWhole || found && dictionary.fold(result.groups.first().first) == dictionary.fold(word)
                val lookup = Lookup(if (isWhole) selected else word, language, result)
                if (isHeadword || expected != null && found) return lookup
                lookups += lookup
            }
            // An inflected word is better than a part of some phrase.
            return lookups.firstOrNull { it.result.baseForms.isNotEmpty() }
                ?: lookups.firstOrNull { it.result.groups.isNotEmpty() }
                ?: lookups.first()
        }

        private fun labels(notes: String?, locale: String): List<String> =
            LABEL.findAll(notes.orEmpty()).map { it.value }.filterNot(PRIORITY::matches).map { label ->
                NOTE_LABELS[label]?.let { (czech, english) -> if (locale == "cs") czech else english } ?: label
            }.toList()
    }
}
