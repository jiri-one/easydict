package one.jiri.easydict

import android.content.ActivityNotFoundException
import android.net.ConnectivityManager
import android.speech.tts.TextToSpeech
import androidx.activity.ComponentActivity
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.junit4.StateRestorationTester
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performFirstLinkClick
import androidx.compose.ui.test.performImeAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.text.AnnotatedString
import androidx.core.app.ActivityOptionsCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.wear.compose.material3.AppScaffold
import java.util.Locale
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import one.jiri.easydict.ui.WatchTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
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

    @get:Rule
    val compose = createAndroidComposeRule<ComponentActivity>()

    @Before
    fun forgetTheDictionary() = ReflectionHelpers.setStaticField(Words::class.java, "search", null)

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

    /** The last letters come together with Done. */
    private fun confirm(text: String) {
        val field = compose.onNode(hasSetTextAction()).fetchSemanticsNode().config
        compose.runOnUiThread {
            assertTrue(field[SemanticsActions.SetText].action!!(AnnotatedString(text)))
            assertTrue(field[SemanticsActions.OnImeAction].action!!())
        }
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
        val restoration = StateRestorationTester(compose)
        restoration.setContent { Watch() }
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
        restoration.emulateSavedInstanceStateRestore()
        waitFor("dog")
        assertEquals(listOf("pes"), recentWords())
        compose.onRoot().performTouchInput { swipeUp() }
        waitFor("led → lead")
        tap("Again")
        assertEquals(listOf(ENGLISH, ENGLISH), asked)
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
        val restoration = StateRestorationTester(compose)
        restoration.setContent { Watch() }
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
        restoration.emulateSavedInstanceStateRestore()
        waitFor("Didn’t catch that")
        tile = ENGLISH
        compose.waitForIdle()
        hear(null)
        tap("Again")
        say("qqqq")
        waitFor("No entry for “qqqq”")
        restoration.emulateSavedInstanceStateRestore()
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
        val field = compose.onNode(hasSetTextAction())
        field.performTextInput("qqqq")
        waitFor("No entry for")
        assertEquals(0, vibrations.size)
        repeat(2) { before ->
            field.performImeAction()
            compose.waitUntil { vibrations.size == before + 1 }
        }
        field.performTextInput("q")
        compose.waitForIdle()
        assertEquals(2, vibrations.size)
        confirm("qqqq")
        compose.waitUntil { vibrations.size == 3 }
    }

    @Test
    fun aFailureFoundAfterTheSystemStoppedTheAppIsFeltOnce() {
        val restoration = StateRestorationTester(compose)
        restoration.setContent { Watch() }
        tap("English")
        // The dictionary cannot answer while the test holds its lock.
        synchronized(Words) {
            say("qqqq")
            restoration.emulateSavedInstanceStateRestore()
        }
        waitFor("No entry for “qqqq”")
        restoration.emulateSavedInstanceStateRestore()
        waitFor("No entry for “qqqq”")
        assertEquals(1, vibrations.size)
        tap("Type")
        synchronized(Words) {
            confirm("qqqqq")
            restoration.emulateSavedInstanceStateRestore()
        }
        waitFor("No entry for “qqqqq”")
        restoration.emulateSavedInstanceStateRestore()
        waitFor("No entry for “qqqqq”")
        assertEquals(2, vibrations.size)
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
        val restoration = StateRestorationTester(compose)
        restoration.setContent { Watch() }
        tap("Czech")
        restoration.emulateSavedInstanceStateRestore()
        say("psa")
        waitFor("psa → pes")
        restoration.emulateSavedInstanceStateRestore()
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
