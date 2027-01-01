package one.jiri.easydict

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.core.net.toUri
import java.util.Locale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.job
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import one.jiri.easydict.api.Language

class Speaker(private val context: Context) {
    private val audio = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private val ready = CompletableDeferred<Boolean>()
    private val engine = lazy {
        TextToSpeech(context.applicationContext) { ready.complete(it == TextToSpeech.SUCCESS) }
    }
    private var utterance = 0
    private var playing: Job? = null

    suspend fun speak(text: String, language: Language): Boolean = withContext(Dispatchers.Main.immediate) {
        val spoken = speechText(text, language)
        if (spoken.isBlank()) return@withContext false
        playing?.cancel()
        playing = coroutineContext.job
        tryVoice { system(spoken, language) } || isOnline(context) && tryVoice { website(spoken, language) }
    }

    private inline fun tryVoice(speak: () -> Boolean): Boolean = try {
        speak()
    } catch (cancelled: CancellationException) {
        throw cancelled
    } catch (_: Exception) {
        false
    }

    private suspend fun system(text: String, language: Language): Boolean {
        val tts = engine.value
        if (!ready.await()) return false
        if (tts.setLanguage(language.locale) < TextToSpeech.LANG_AVAILABLE) return false
        val voice = tts.voice ?: return false
        if (TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED in voice.features.orEmpty()) return false
        tts.setAudioAttributes(audio)

        val id = (++utterance).toString()
        val finished = CompletableDeferred<Boolean>()
        tts.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String) = Unit

            override fun onDone(utteranceId: String) {
                if (utteranceId == id) finished.complete(true)
            }

            @Suppress("OVERRIDE_DEPRECATION")
            override fun onError(utteranceId: String) {
                if (utteranceId == id) finished.complete(false)
            }

            override fun onStop(utteranceId: String, interrupted: Boolean) {
                if (utteranceId == id) finished.cancel()
            }
        })
        if (tts.speak(text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) return false
        try {
            return finished.await()
        } finally {
            if (!finished.isCompleted && id == utterance.toString()) tts.stop()
        }
    }

    private suspend fun website(text: String, language: Language): Boolean {
        val url = "https://easydict.jiri.one/api/speech".toUri().buildUpon()
            .appendQueryParameter("lang", language.column)
            .appendQueryParameter("q", text)
            .build()
        val started = CompletableDeferred<Boolean>()
        val finished = CompletableDeferred<Boolean>()
        val player = MediaPlayer()
        try {
            player.setAudioAttributes(audio)
            player.setOnPreparedListener {
                it.start()
                started.complete(true)
            }
            player.setOnCompletionListener { finished.complete(true) }
            player.setOnErrorListener { _, _, _ ->
                started.complete(false)
                finished.complete(false)
            }
            player.setDataSource(url.toString())
            player.prepareAsync()
            // The player itself admits a failure only after half a minute.
            return withTimeoutOrNull(10_000) { started.await() } == true && finished.await()
        } finally {
            player.release()
        }
    }

    fun stop() {
        playing?.cancel()
    }

    fun close() {
        stop()
        if (engine.isInitialized()) engine.value.shutdown()
    }
}

val Language.locale: Locale
    get() = if (this == Language.ENGLISH) Locale.US else Locale.forLanguageTag("cs-CZ")
