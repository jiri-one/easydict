package one.jiri.easydict

import java.io.File
import one.jiri.easydict.api.Language
import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class SpeechTextTest {
    @Test
    fun speaksLikeThePhone() {
        val lookup = File(requireNotNull(System.getenv("LOOKUP_CASES")))
        val cases = JSONArray(lookup.resolveSibling("../speech_text.json").readText())
        repeat(cases.length()) { index ->
            val case = cases.getJSONArray(index)
            val language = Language.entries.first { it.column == case.getString(1) }
            assertEquals(case.toString(), case.getString(2), speechText(case.getString(0), language))
        }
    }
}
