package one.jiri.easydict

import android.media.AudioAttributes
import android.media.MediaPlayer
import android.net.ConnectivityManager
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.Voice
import java.time.Duration
import java.util.Locale
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.runBlocking
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.shadows.ShadowMediaPlayer
import org.robolectric.shadows.ShadowMediaPlayer.State
import org.robolectric.shadows.ShadowTextToSpeech
import org.robolectric.shadows.util.DataSource

@RunWith(RobolectricTestRunner::class)
class SpeakerTest {
    private val speaker = Speaker(RuntimeEnvironment.getApplication())
    private val tts get() = shadowOf(ShadowTextToSpeech.getLastTextToSpeechInstance())
    private val players = mutableListOf<ShadowMediaPlayer>()

    @Before
    fun listen() {
        ShadowMediaPlayer.setCreateListener { _, shadow -> players += shadow }
        ShadowTextToSpeech.addLanguageAvailability(Locale.US)
    }

    @After
    fun close() = speaker.close()

    private fun CoroutineScope.speak(text: String, language: Language = ENGLISH) =
        async(Dispatchers.Main.immediate) { speaker.speak(text, language) }

    private fun website(query: String) {
        val source = DataSource.toDataSource("https://easydict.jiri.one/api/speech?$query")
        ShadowMediaPlayer.addMediaInfo(source, ShadowMediaPlayer.MediaInfo(500, -1))
    }

    @Test
    fun waitsForTheSystemVoiceToFinish() = runBlocking {
        assertFalse(speaker.speak("(gloss)", ENGLISH))
        assertNull(ShadowTextToSpeech.getLastTextToSpeechInstance())
        val result = speak("borrow sth. (gloss)")
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        assertEquals(Locale.US, tts.currentLanguage)
        assertEquals("borrow something", tts.lastSpokenText)
        assertFalse(result.isCompleted)
        shadowOf(Looper.getMainLooper()).idle()
        assertTrue(result.isCompleted)
        assertTrue(result.await())
        assertTrue(players.isEmpty())
        speaker.close()
        assertTrue(tts.isShutdown)
    }

    @Implements(TextToSpeech::class)
    class NoEngine : ShadowTextToSpeech() {
        @Implementation
        override fun initTts(): Int {
            onInitListener.onInit(TextToSpeech.ERROR)
            return TextToSpeech.ERROR
        }
    }

    @Test
    @Config(shadows = [NoEngine::class])
    fun playsTheWebsiteVoiceWhenTheConstructorReportsNoEngine() = runBlocking {
        website("lang=cze&q=s%C5%AFl%20%26%20pep%C5%99")
        val result = speak("sůl & pepř (koření)", CZECH)
        val player = players.single()
        assertEquals(State.PREPARING, player.state)
        assertEquals(AudioAttributes.USAGE_MEDIA, player.audioAttributes.usage)
        assertEquals(AudioAttributes.CONTENT_TYPE_SPEECH, player.audioAttributes.contentType)
        player.invokePreparedListener()
        assertTrue(player.isReallyPlaying)
        assertFalse(result.isCompleted)
        player.invokeCompletionListener()
        assertTrue(result.isCompleted)
        assertTrue(result.await())
        assertEquals(State.END, player.state)
    }

    @Test
    fun missingLanguageAndWebsiteErrorGiveUpAfterOneAttempt() = runBlocking {
        website("lang=cze&q=pes")
        val result = speak("pes", CZECH)
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        assertEquals(Locale.forLanguageTag("cs-CZ"), tts.currentLanguage)
        assertNull(tts.lastSpokenText)
        players.single().invokeErrorListener(MediaPlayer.MEDIA_ERROR_UNKNOWN, MediaPlayer.MEDIA_ERROR_IO)
        assertTrue(result.isCompleted)
        assertFalse(result.await())
        assertEquals(State.END, players.single().state)
    }

    @Test
    fun aWebsiteThatCannotBeReachedDoesNotKeepTheUserWaiting() = runBlocking {
        website("lang=cze&q=pes")
        val silent = speak("pes", CZECH)
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(9))
        assertFalse(silent.isCompleted)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(1))
        assertTrue(silent.isCompleted)
        assertFalse(silent.await())
        assertEquals(State.END, players.single().state)

        val connectivity = RuntimeEnvironment.getApplication().getSystemService(ConnectivityManager::class.java)
        shadowOf(connectivity).setDefaultNetworkActive(false)
        assertFalse(speaker.speak("pes", CZECH))
        assertEquals(1, players.size)
    }

    @Test
    fun missingVoiceDataUsesTheWebsiteAndCancellationReleasesThePlayer() = runBlocking {
        website("lang=eng&q=dog")
        val result = speak("dog")
        ShadowTextToSpeech.getLastTextToSpeechInstance().voice = Voice(
            "absent", Locale.US, Voice.QUALITY_NORMAL, Voice.LATENCY_NORMAL, false,
            setOf(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED),
        )
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        assertNull(tts.lastSpokenText)
        val player = players.single()
        player.invokePreparedListener()
        assertTrue(player.isReallyPlaying)
        result.cancel()
        assertEquals(State.END, player.state)
        assertTrue(result.isCancelled)
    }

    @Test
    fun systemErrorDuringSpeechFallsBackToTheWebsite() = runBlocking {
        website("lang=eng&q=dog")
        val result = speak("dog")
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        assertEquals("dog", tts.lastSpokenText)
        tts.utteranceProgressListener.onError("1", TextToSpeech.ERROR_OUTPUT)
        val player = players.single()
        player.invokePreparedListener()
        shadowOf(Looper.getMainLooper()).idle()
        assertFalse(result.isCompleted)
        player.invokeCompletionListener()
        assertTrue(result.isCompleted)
        assertTrue(result.await())
    }

    @Test
    fun cancellingBeforeOrDuringSpeechNeverStartsTheWebsiteOrFinishesTheNextWord() = runBlocking {
        speak("first").cancel()
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        assertNull(tts.lastSpokenText)
        val old = speak("second")
        assertFalse(tts.isStopped)
        old.cancel()
        assertTrue(tts.isStopped)
        val next = speak("third")
        tts.utteranceProgressListener.onError("1", TextToSpeech.ERROR_OUTPUT)
        tts.utteranceProgressListener.onDone("1")
        assertFalse(next.isCompleted)
        shadowOf(Looper.getMainLooper()).idle()
        assertTrue(next.isCompleted)
        assertTrue(next.await())
        assertEquals(listOf("second", "third"), tts.spokenTextList)
        assertTrue(players.isEmpty())
    }

    @Test
    fun anInterruptionIsNotAnErrorAndClosingStopsAWebsiteRequest() = runBlocking {
        val interrupted = speak("hello")
        tts.onInitListener.onInit(TextToSpeech.SUCCESS)
        tts.utteranceProgressListener.onStop("1", true)
        assertTrue(interrupted.isCancelled)
        assertTrue(players.isEmpty())

        website("lang=cze&q=pes")
        val waiting = speak("pes", CZECH)
        assertEquals(State.PREPARING, players.single().state)
        speaker.close()
        assertTrue(waiting.isCancelled)
        assertEquals(State.END, players.single().state)
        assertTrue(tts.isShutdown)
    }
}
