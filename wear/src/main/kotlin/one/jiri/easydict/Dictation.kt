package one.jiri.easydict

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.speech.RecognizerIntent
import androidx.activity.result.contract.ActivityResultContract
import one.jiri.easydict.api.Language

/** Null when the user closed the dictation. */
class Dictation : ActivityResultContract<Language, List<String>?>() {
    override fun createIntent(context: Context, input: Language) =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, input.locale.toLanguageTag())
            .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)

    override fun parseResult(resultCode: Int, intent: Intent?): List<String>? {
        if (resultCode == Activity.RESULT_CANCELED) return null
        return intent?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS).orEmpty().filter(String::isNotBlank)
    }
}
