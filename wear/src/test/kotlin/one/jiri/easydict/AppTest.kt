package one.jiri.easydict

import android.content.ActivityNotFoundException
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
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
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.core.app.ActivityOptionsCompat
import androidx.wear.compose.material3.AppScaffold
import java.io.File
import java.util.Locale
import one.jiri.easydict.api.Language
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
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
import org.robolectric.shadows.ShadowNetworkCapabilities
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

    private fun hear(guesses: List<String>?) = compose.runOnUiThread { recogniser.dispatchResult(request, guesses) }

    private fun say(vararg guesses: String) = hear(guesses.toList())

    private fun back() = compose.runOnUiThread { compose.activity.onBackPressedDispatcher.onBackPressed() }

    private fun goOnline() {
        val network = ShadowNetworkCapabilities.newInstance()
        shadowOf(network).addCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        val manager = context.getSystemService(ConnectivityManager::class.java)
        shadowOf(manager).setNetworkCapabilities(manager.activeNetwork, network)
    }

    private fun recentWords() = Recent(context).all().map { it.word }

    @Test
    fun aSpokenWordShowsItsTranslationsAndStaysInRecent() {
        goOnline()
        compose.setContent { Watch() }
        tap("English")
        say("Reluctant.")
        waitFor("neochotný")
        tap("Again")
        assertEquals(listOf(ENGLISH, ENGLISH), asked)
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
        compose.setContent { Watch() }
        tap("English")
        say("thorough", "reluctant")
        waitFor("thorough")
        assertEquals(listOf("thorough"), recentWords())
        compose.onRoot().performTouchInput { swipeUp() }
        tap("reluctant")
        waitFor("neochotný")
        compose.waitUntil { recentWords() == listOf("reluctant") }
        compose.onRoot().performTouchInput { swipeUp() }
        waitFor("thorough")
    }

    @Test
    fun everyFailureSaysWhy() {
        compose.setContent { Watch() }
        hasDictation = false
        tap("Czech")
        waitFor("This watch has no dictation")
        hasDictation = true
        tap("Again")
        hear(null)
        waitFor("Dictation needs the internet")
        goOnline()
        tap("Again")
        say()
        waitFor("Didn’t catch that")
        tap("Again")
        say("qqqq")
        waitFor("“qqqq” is not in the dictionary")
        assertEquals(listOf(CZECH, CZECH, CZECH), asked)
        assertEquals(List(4) { HapticFeedbackType.Reject }, vibrations)
        tap("Type")
        waitFor("Type a word")
    }

    @Test
    fun leavingTheDictationChangesNothing() {
        goOnline()
        compose.setContent { Watch() }
        tap("Czech")
        hear(null)
        waitFor("English")
        assertEquals(emptyList<HapticFeedbackType>(), vibrations)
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
        back()
        waitFor("Czech")
    }

    @Test
    fun typingAgainStartsWithAnEmptyField() {
        compose.setContent { Watch() }
        tap("Type")
        compose.onNode(hasSetTextAction()).performTextInput("reluctant")
        waitFor("neochotný")
        compose.onNodeWithText("neochotný", substring = true).performClick()
        waitFor("Again")
        tap("Again")
        waitFor("Type a word")
        assertEquals(emptyList<Language>(), asked)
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
        val checksum = context.assets.open("flutter_assets/assets/dictionary/easydict.sha256").reader().readText()
        val copy = File(context.getDatabasePath("easydict-${checksum.take(16)}.sqlite").path + ".api.partial")
        copy.resolve("obstacle").mkdirs()
        compose.setContent { Watch() }
        tap("English")
        say("reluctant")
        waitFor("no space for the dictionary")
        copy.deleteRecursively()
        tap("Again")
        say("reluctant")
        waitFor("neochotný")
    }

    @Test
    fun aTapReadsExactlyThatWordOrSaysWhyNot() {
        ShadowTextToSpeech.addLanguageAvailability(Locale.US)
        ShadowTextToSpeech.addLanguageAvailability(Locale.forLanguageTag("cs-CZ"))
        compose.setContent { Watch() }
        tap("English")
        say("reluctant")
        waitFor("neochotný")
        tap("reluctant")
        val voice = shadowOf(ShadowTextToSpeech.getLastTextToSpeechInstance())
        compose.runOnUiThread { voice.onInitListener.onInit(TextToSpeech.SUCCESS) }
        assertEquals("reluctant", voice.lastSpokenText)
        compose.onNodeWithText("neochotný", substring = true).performFirstLinkClick()
        compose.waitUntil { voice.spokenTextList.size == 2 }
        assertEquals(Locale.forLanguageTag("cs-CZ"), voice.currentLanguage)

        ShadowTextToSpeech.reset()
        tap("reluctant")
        compose.waitUntil { ShadowToast.getTextOfLatestToast() == "Reading aloud needs the internet" }
        assertEquals(listOf(HapticFeedbackType.Reject), vibrations)
    }
}
