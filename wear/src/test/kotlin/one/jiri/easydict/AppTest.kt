package one.jiri.easydict

import android.content.ActivityNotFoundException
import android.net.ConnectivityManager
import android.os.Parcel
import android.speech.tts.TextToSpeech
import android.view.inputmethod.EditorInfo
import androidx.activity.ComponentActivity
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.LocalSaveableStateRegistry
import androidx.compose.runtime.saveable.SaveableStateRegistry
import androidx.compose.runtime.setValue
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.ViewRootForTest
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performFirstLinkClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTextInputSelection
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.text.TextRange
import androidx.core.app.ActivityOptionsCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.wear.compose.material3.AppScaffold
import java.util.Locale
import kotlinx.coroutines.test.StandardTestDispatcher
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import one.jiri.easydict.ui.MessageScreen
import one.jiri.easydict.ui.WatchTheme
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowTextToSpeech
import org.robolectric.shadows.ShadowToast
import org.robolectric.util.ReflectionHelpers

@RunWith(RobolectricTestRunner::class)
@Config(qualifiers = "w227dp-h227dp-round-watch-xhdpi")
class AppTest {
    private val context = RuntimeEnvironment.getApplication()
    private val asked = mutableListOf<Language>()
    private val vibrations = mutableListOf<HapticFeedbackType>()
    private var ambient by mutableStateOf(false)
    private var tile by mutableStateOf<Language?>(null)
    private var state by mutableStateOf<SaveableStateRegistry?>(SaveableStateRegistry(null) { true })
    private val saved = Parcel.obtain()
    private var hasDictation = true
    private var request = 0

    private val screen = object : LifecycleOwner { override val lifecycle = LifecycleRegistry(this) }

    private val recogniser =
        object : ActivityResultRegistry(), ActivityResultRegistryOwner {
            override val activityResultRegistry = this

            override fun <I, O> onLaunch(
                requestCode: Int,
                contract: ActivityResultContract<I, O>,
                input: I,
                options: ActivityOptionsCompat?,
            ) {
                if (!hasDictation) throw ActivityNotFoundException()
                asked += input as Language
                request = requestCode
            }
        }

    // The default dispatcher sometimes draws a frame on the thread that has just read the dictionary.
    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>(StandardTestDispatcher())

    /** The previous test can still be opening it. */
    @Before
    fun forgetTheDictionary() =
        synchronized(Words) { ReflectionHelpers.setStaticField(Words::class.java, "search", null) }

    @Before
    fun lookAtTheWatch() {
        screen.lifecycle.currentState = Lifecycle.State.RESUMED
    }

    @Composable
    private fun Watch() {
        val haptics =
            object : HapticFeedback {
                override fun performHapticFeedback(hapticFeedbackType: HapticFeedbackType) {
                    vibrations += hapticFeedbackType
                }
            }
        CompositionLocalProvider(
            LocalSaveableStateRegistry provides (state ?: return),
            LocalActivityResultRegistryOwner provides recogniser,
            LocalLifecycleOwner provides screen,
            LocalHapticFeedback provides haptics,
        ) {
            WatchTheme(ambient) { AppScaffold { App(ambient, tile, onTileHandled = { tile = null }) } }
        }
    }

    private fun tap(text: String) = compose.onNodeWithText(text).performClick()

    private fun waitFor(text: String) {
        compose.waitUntil(10_000) { compose.onAllNodesWithText(text, substring = true).fetchSemanticsNodes().isNotEmpty() }
        compose.onNodeWithText(text, substring = true).assertIsDisplayed()
    }

    private fun lookAway() {
        screen.lifecycle.currentState = Lifecycle.State.STARTED
    }

    private fun hear(guesses: List<String>?) =
        compose.runOnUiThread {
            lookAway()
            recogniser.dispatchResult(request, guesses)
            lookAtTheWatch()
        }

    private fun say(vararg guesses: String) = hear(guesses.toList())

    /** The last letters come in one batch with Done, so they reach the field after it. */
    private fun confirm(letters: String) {
        val view = (compose.onNode(hasSetTextAction()).fetchSemanticsNode().root as ViewRootForTest).view
        compose.runOnUiThread {
            val keyboard = view.onCreateInputConnection(EditorInfo())!!
            keyboard.beginBatchEdit()
            keyboard.commitText(letters, 1)
            keyboard.performEditorAction(EditorInfo.IME_ACTION_DONE)
            keyboard.endBatchEdit()
        }
    }

    /** Saves the app even before its next frame and through a parcel, which StateRestorationTester cannot. */
    private fun leave() =
        compose.runOnUiThread {
            screen.lifecycle.currentState = Lifecycle.State.CREATED
            saved.setDataPosition(0)
            saved.writeMap(state!!.performSave())
        }

    private fun comeBack() {
        compose.runOnUiThread(::lookAtTheWatch)
        compose.waitForIdle()
    }

    /** The system removed the app after the last [leave] and something may have [waited] for it. */
    private fun restore(waited: () -> Unit = {}) {
        compose.runOnUiThread { state = null }
        compose.waitForIdle()
        waited()
        saved.setDataPosition(0)
        val map = saved.readHashMap(javaClass.classLoader, String::class.java, List::class.java)
        state = SaveableStateRegistry(map) { true }
        comeBack()
    }

    private fun restart() {
        leave()
        restore()
    }

    private fun back() = compose.runOnUiThread { compose.activity.onBackPressedDispatcher.onBackPressed() }

    private fun setOnline(online: Boolean) =
        shadowOf(context.getSystemService(ConnectivityManager::class.java)).setDefaultNetworkActive(online)

    private fun recentWords() = Recent(context).all().map { it.word }

    @Test
    fun aSpokenWordShowsItsTranslationsAndStaysInRecent() {
        compose.setContent { Watch() }
        tap("English")
        say("Reluctant.")
        waitFor("neochotný")
        tap("Again")
        assertEquals(listOf(ENGLISH, ENGLISH), asked)
        setOnline(false)
        hear(null)
        waitFor("neochotný")
        back()
        waitFor("Czech")
        compose.onRoot().performTouchInput { swipeUp() }
        tap("reluctant")
        waitFor("Again")
        assertEquals(listOf("reluctant"), recentWords())
        assertEquals(emptyList<HapticFeedbackType>(), vibrations)
    }

    @Test
    fun anotherGuessReplacesTheMisheardWord() {
        ShadowTextToSpeech.addLanguageAvailability(Locale.US)
        compose.setContent { Watch() }
        tap("English")
        say("led", "pes")
        waitFor("led → lead")
        assertEquals(listOf("led"), recentWords())
        tap("led → lead")
        compose.onRoot().performTouchInput { swipeUp() }
        tap("pes")
        waitFor("dog")
        val voice = shadowOf(ShadowTextToSpeech.getLastTextToSpeechInstance())
        compose.runOnUiThread { voice.onInitListener.onInit(TextToSpeech.SUCCESS) }
        assertEquals(null, voice.lastSpokenText)
        compose.waitUntil { recentWords() == listOf("pes") }
        restart()
        waitFor("dog")
        assertEquals(listOf("pes"), recentWords())
        compose.onRoot().performTouchInput { swipeUp() }
        waitFor("led → lead")
        tap("Again")
        hear(null)
        waitFor("dog")
        tap("Again")
        assertEquals(listOf(ENGLISH, ENGLISH, ENGLISH), asked)
        say("led", "pes")
        restart()
        compose.waitUntil { recentWords() == listOf("led", "pes") }
    }

    @Test
    fun aSecondQuickTapOpensNoOtherDictation() {
        compose.setContent { Watch() }
        tap("English")
        tap("Czech")
        assertEquals(listOf(ENGLISH), asked)
    }

    @Test
    fun everyFailureSaysWhy() {
        setOnline(false)
        compose.setContent { Watch() }
        hasDictation = false
        tap("Czech")
        waitFor("No dictation on this watch")
        hasDictation = true
        tap("Again")
        hear(null)
        waitFor("Dictation needs the internet")
        tap("Again")
        say()
        waitFor("Dictation needs the internet")
        setOnline(true)
        tap("Again")
        say()
        waitFor("Didn’t catch that")
        tile = ENGLISH
        compose.waitForIdle()
        hear(null)
        restart()
        waitFor("Didn’t catch that")
        tap("Again")
        say("qqqq")
        waitFor("No entry for “qqqq”")
        restart()
        waitFor("No entry for “qqqq”")
        assertEquals(listOf(CZECH, CZECH, CZECH, ENGLISH, CZECH), asked)
        assertEquals(List(5) { HapticFeedbackType.Reject }, vibrations)
    }

    @Test
    fun anUnknownTypedWordIsFeltOnlyWhenConfirmed() {
        compose.setContent { Watch() }
        tap("Type")
        confirm("psa")
        waitFor("psa → pes")
        confirm("qq")
        waitFor("No entry for")
        assertEquals(1, vibrations.size)
        val field = compose.onNode(hasSetTextAction())
        field.performTextReplacement("psa")
        waitFor("psa → pes")
        field.performImeAction()
        field.performTextInput("qq")
        waitFor("No entry for")
        assertEquals(1, vibrations.size)
        repeat(2) { before ->
            field.performImeAction()
            compose.waitUntil { vibrations.size == before + 2 }
        }
    }

    @Test
    fun onlyAnEditTakesTheConfirmationBack() {
        compose.setContent { Watch() }
        tap("Type")
        val field = compose.onNode(hasSetTextAction())
        // The dictionary cannot answer while the test holds its lock.
        synchronized(Words) {
            field.performTextInput("psaqq")
            field.performImeAction()
            field.performTextReplacement("psa")
        }
        waitFor("psa → pes")
        field.performTextInput("qq")
        waitFor("No entry for “psaqq”")
        assertEquals(0, vibrations.size)
        synchronized(Words) {
            field.performTextInput("qq")
            repeat(2) { field.performImeAction() }
            field.performTextInputSelection(TextRange.Zero)
        }
        waitFor("No entry for “psaqqqq”")
        assertEquals(1, vibrations.size)
    }

    @Test
    fun doneInEveryFrameConfirmsNoLaterText() {
        compose.setContent { Watch() }
        tap("Type")
        val field = compose.onNode(hasSetTextAction())
        field.performTextInput("psa")
        waitFor("psa → pes")
        compose.mainClock.autoAdvance = false
        repeat(5) {
            field.performImeAction()
            compose.mainClock.advanceTimeByFrame()
        }
        compose.mainClock.autoAdvance = true
        field.performTextInput("qq")
        waitFor("No entry for")
        assertEquals(0, vibrations.size)
    }

    @Test
    fun aFailureFoundAfterTheSystemStoppedTheAppIsFeltOnce() {
        compose.setContent { Watch() }
        tap("English")
        // The dictionary cannot answer while the test holds its lock.
        synchronized(Words) {
            say("qqqq")
            compose.waitForIdle()
            restart()
        }
        waitFor("No entry for “qqqq”")
        restart()
        waitFor("No entry for “qqqq”")
        assertEquals(1, vibrations.size)
        tap("Again")
        say("qqqq")
        restart()
        waitFor("No entry for “qqqq”")
        compose.waitUntil { vibrations.size == 2 }
        tap("Type")
        confirm("qqqq")
        restart()
        waitFor("No entry for “qqqq”")
        restart()
        waitFor("No entry for “qqqq”")
        assertEquals(3, vibrations.size)
        compose.onNode(hasSetTextAction()).performClick()
        synchronized(Words) {
            confirm("q")
            compose.waitForIdle()
            restart()
        }
        waitFor("No entry for “qqqqq”")
        assertEquals(4, vibrations.size)
    }

    @Test
    fun aFailureFoundBehindAnotherAppIsOnlyShown() {
        compose.setContent { Watch() }
        tap("English")
        // The dictionary cannot answer while the test holds its lock.
        synchronized(Words) {
            say("qqqq")
            leave()
        }
        waitFor("No entry for “qqqq”")
        comeBack()
        tap("Type")
        synchronized(Words) {
            confirm("qqqqq")
            leave()
        }
        waitFor("No entry for “qqqqq”")
        comeBack()
        assertEquals(0, vibrations.size)
        restore()
        waitFor("No entry for “qqqqq”")
        assertEquals(1, vibrations.size)
    }

    @Test
    fun aDictationThatOutlivedTheAppDoesNotRepeatTheOldFailure() {
        compose.setContent { Watch() }
        tap("English")
        say()
        waitFor("Didn’t catch that")
        tap("Again")
        leave()
        restore { say("pes") }
        waitFor("dog")
        assertEquals(1, vibrations.size)
    }

    @Test
    fun aMessageIsFeltInItsFirstFrame() {
        val order = mutableListOf<String>()
        compose.setContent {
            LaunchedEffect(Unit) { order += "after the frame" }
            WatchTheme(ambient) { MessageScreen("qqqq", { order += "felt" }, {}, {}) }
        }
        compose.waitForIdle()
        assertEquals("felt", order.first())
    }

    @Test
    fun noLetterIsLostWhenTypedFast() {
        compose.setContent { Watch() }
        tap("Type")
        compose.waitForIdle()
        val field = compose.onNode(hasSetTextAction())
        compose.mainClock.autoAdvance = false
        for (letter in "reluctant") {
            field.performTextInput(letter.toString())
            compose.mainClock.advanceTimeByFrame()
        }
        compose.mainClock.autoAdvance = true
        field.assertTextEquals("reluctant")
        waitFor("neochotný")
    }

    @Test
    fun typingOffersWordsAndBackReturnsToThem() {
        compose.setContent { Watch() }
        tap("Type")
        compose.onNode(hasSetTextAction()).performTextInput("relucta")
        waitFor("neochotný")
        tap("reluctant")
        waitFor("neochotný")
        compose.waitUntil { recentWords() == listOf("reluctant") }
        back()
        waitFor("neochotný")
        compose.onNode(hasSetTextAction()).assertTextEquals("relucta")
        tap("reluctant")
        waitFor("Again")
        tap("Again")
        waitFor("Type a word")
        assertEquals(emptyList<Language>(), asked)
        back()
        waitFor("Czech")
    }

    @Test
    fun theDimmedScreenKeepsOnlyTheWordAndItsTranslations() {
        compose.setContent { Watch() }
        tap("English")
        say("reluctant")
        waitFor("neochotný")
        ambient = true
        compose.waitForIdle()
        waitFor("neochotný")
        compose.onNodeWithText("Again").assertDoesNotExist()
        ambient = false
        waitFor("Again")
    }

    @Test
    fun theTileStartsTheDictationOnce() {
        tile = CZECH
        compose.setContent { Watch() }
        compose.waitForIdle()
        assertEquals(null, tile)
        say("psa")
        waitFor("psa → pes")
        assertEquals(listOf(CZECH), asked)

        lookAway()
        tile = ENGLISH
        compose.waitForIdle()
        assertEquals(listOf(CZECH), asked)
        lookAtTheWatch()
        compose.waitUntil { asked == listOf(CZECH, ENGLISH) }
    }

    @Test
    fun aWordHeardAfterTheSystemStoppedTheAppIsStillTranslated() {
        compose.setContent { Watch() }
        tap("Czech")
        restart()
        say("psa")
        waitFor("psa → pes")
        restart()
        waitFor("psa → pes")
    }

    @Test
    fun withoutSpaceForTheDictionaryItSaysSo() {
        val databases = context.getDatabasePath("any").parentFile!!
        databases.delete()
        databases.createNewFile()
        compose.setContent { Watch() }
        tap("English")
        say("reluctant")
        waitFor("no space for the dictionary")
        tap("Type")
        waitFor("no space for the dictionary")
        synchronized(Words) {
            confirm("relucta")
            compose.waitForIdle()
            back()
            restart()
        }
        tap("Type")
        waitFor("no space for the dictionary")
        assertEquals(1, vibrations.size)
        databases.delete()
        compose.onNode(hasSetTextAction()).performTextInput("relucta")
        waitFor("neochotný")
    }

    @Test
    fun aTapReadsExactlyThatWordOrSaysWhyNot() {
        ShadowTextToSpeech.addLanguageAvailability(Locale.US)
        ShadowTextToSpeech.addLanguageAvailability(Locale.forLanguageTag("cs-CZ"))
        compose.setContent { Watch() }
        tap("Czech")
        say("zena")
        waitFor("woman")
        tap("žena")
        tap("Again")
        val voice = shadowOf(ShadowTextToSpeech.getLastTextToSpeechInstance())
        compose.runOnUiThread { voice.onInitListener.onInit(TextToSpeech.SUCCESS) }
        assertEquals(null, voice.lastSpokenText)
        tap("žena")
        assertEquals("žena", voice.lastSpokenText)
        compose.onNodeWithText("woman", substring = true).performFirstLinkClick()
        compose.waitUntil { voice.spokenTextList.size == 2 }
        assertEquals(Locale.US, voice.currentLanguage)

        ShadowTextToSpeech.reset()
        setOnline(false)
        tap("žena")
        compose.waitUntil { ShadowToast.getTextOfLatestToast() == "Reading aloud needs the internet" }
        assertEquals(listOf(HapticFeedbackType.Reject), vibrations)
    }
}
