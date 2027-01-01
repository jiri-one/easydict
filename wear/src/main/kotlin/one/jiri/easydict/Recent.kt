package one.jiri.easydict

import android.content.Context
import androidx.core.content.edit
import one.jiri.easydict.api.Language
import org.json.JSONArray
import org.json.JSONObject

class Recent(context: Context) {
    private val preferences = context.getSharedPreferences("recent", Context.MODE_PRIVATE)

    fun all(): List<Answer> = try {
        JSONArray(preferences.getString("words", "[]")).objects().map { item ->
            Answer(
                item.getString("word"),
                Language.entries.first { it.iso == item.getString("language") },
                item.getString("title"),
                item.getJSONArray("translations").strings(),
            )
        }
    } catch (_: Exception) {
        emptyList()
    }

    fun add(answer: Answer) = replace(answer, answer)

    fun replace(wrong: Answer, answer: Answer) {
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
