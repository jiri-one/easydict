package one.jiri.easydict

import android.content.Context
import androidx.core.content.edit
import one.jiri.easydict.api.Language
import org.json.JSONArray
import org.json.JSONObject

class Recent(context: Context) {
    private val preferences = context.getSharedPreferences("recent", Context.MODE_PRIVATE)

    fun all(): List<Answer> = try {
        val words = JSONArray(preferences.getString("words", "[]"))
        List(minOf(10, words.length())) { index ->
            val item = words.getJSONObject(index)
            val translations = item.getJSONArray("translations")
            Answer(
                item.get("word") as String,
                Language.entries.first { it.iso == item.getString("language") },
                item.get("title") as String,
                List(translations.length()) { translations.get(it) as String },
            )
        }
    } catch (_: Exception) {
        emptyList()
    }

    fun add(answer: Answer) = replace(answer, answer)

    fun replace(wrong: Answer, answer: Answer) = synchronized(preferences) {
        val others = all().filterNot { it.sameWord(wrong) || it.sameWord(answer) }
        val words = JSONArray((listOf(answer) + others).take(10).map {
            JSONObject()
                .put("word", it.word)
                .put("language", it.language.iso)
                .put("title", it.title)
                .put("translations", JSONArray(it.translations))
        })
        preferences.edit { putString("words", words.toString()) }
    }

    private fun Answer.sameWord(other: Answer) = language == other.language && word.equals(other.word, ignoreCase = true)
}
