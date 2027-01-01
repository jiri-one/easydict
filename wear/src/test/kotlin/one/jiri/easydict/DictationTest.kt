package one.jiri.easydict

import android.app.Activity
import android.content.Intent
import android.speech.RecognizerIntent
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class DictationTest {
    private val dictation = Dictation()

    @Test
    fun asksForTheChosenLanguage() {
        for ((language, tag) in listOf(ENGLISH to "en-US", CZECH to "cs-CZ")) {
            val intent = dictation.createIntent(RuntimeEnvironment.getApplication(), language)
            assertEquals(RecognizerIntent.ACTION_RECOGNIZE_SPEECH, intent.action)
            assertEquals(tag, intent.getStringExtra(RecognizerIntent.EXTRA_LANGUAGE))
        }
    }

    @Test
    fun tellsGuessesFromSilenceAndFromLeaving() {
        val heard = Intent().putStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS, arrayListOf("led", " ", "let"))
        assertEquals(listOf("led", "let"), dictation.parseResult(Activity.RESULT_OK, heard))
        assertTrue(dictation.parseResult(Activity.RESULT_OK, null)!!.isEmpty())
        assertTrue(dictation.parseResult(RecognizerIntent.RESULT_NO_MATCH, null)!!.isEmpty())
        assertNull(dictation.parseResult(Activity.RESULT_CANCELED, null))
    }
}
