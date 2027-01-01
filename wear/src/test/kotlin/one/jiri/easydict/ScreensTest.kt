package one.jiri.easydict

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.text.input.rememberTextFieldState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.ViewRootForTest
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.graphics.get
import androidx.core.view.drawToBitmap
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.compose.material3.TimeSource
import androidx.wear.compose.material3.TimeText
import com.github.takahirom.roborazzi.RoborazziOptions
import com.github.takahirom.roborazzi.captureRoboImage
import kotlin.math.hypot
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import one.jiri.easydict.ui.AmbientScreen
import one.jiri.easydict.ui.AnswerScreen
import one.jiri.easydict.ui.MessageScreen
import one.jiri.easydict.ui.PreparingScreen
import one.jiri.easydict.ui.StartScreen
import one.jiri.easydict.ui.TypingScreen
import one.jiri.easydict.ui.WatchTheme
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.ExternalResource
import org.junit.runner.RunWith
import org.robolectric.ParameterizedRobolectricTestRunner
import org.robolectric.ParameterizedRobolectricTestRunner.Parameters
import org.robolectric.RuntimeEnvironment

private val short = Answer("okap", CZECH, "okap", listOf("gutter", "drainpipe"))
private val typical = Answer("reluctant", ENGLISH, "reluctant", listOf("neochotný", "zdráhavý", "odporující"))
private val wide = Answer("zaměstnanec", CZECH, "zaměstnanec", listOf("man", "employee"))
private val inflected =
    Answer(
        "spolupracovníkům",
        CZECH,
        "spolupracovníkům → spolupracovník",
        listOf("fellow", "assistant", "associate", "contributor", "co-worker", "collaborator"),
    )
private val hyphenated = Answer("metr-kilo-sekunda", CZECH, "metr-kilo-sekunda", listOf("meter-kilogram-second"))
private val brightest =
    listOf(
        Answer("unfriendliest", ENGLISH, "unfriendliest → unfriendly", listOf("nejnepřátelštější", "nepřátelský")),
        Answer(
            "zmezinárodnění",
            CZECH,
            "zmezinárodnění → zmezinárodněný",
            listOf("internationalization", "internationalisation", "i18n", "internationalized"),
        ),
    )
private val long =
    Answer(
        "better",
        ENGLISH,
        "better → good, well",
        listOf(
            "více", "lepší", "lépe", "raději", "líp", "zlepšit", "zdokonalit", "sázející", "sázkař", "dobrý", "hodný",
            "správný", "užitek", "výhoda", "dobro", "kvalitní", "dobře", "studna", "pramen", "vrt", "zdráv",
        ),
    )

@RunWith(ParameterizedRobolectricTestRunner::class)
class ScreensTest(private val language: String, private val size: Int, private val fontScale: Float) {
    @get:Rule(order = 0)
    val device =
        object : ExternalResource() {
            override fun before() {
                RuntimeEnvironment.setQualifiers("$language-w${size}dp-h${size}dp-round-watch-xhdpi")
                RuntimeEnvironment.setFontScale(fontScale)
            }
        }

    @get:Rule(order = 1)
    val compose = createComposeRule()

    @Test
    fun start() = check("start") { StartScreen(emptyList(), {}, {}, {}) }

    @Test
    fun recent() = check("recent", scrolled = true) { StartScreen(listOf(typical, long, short), {}, {}, {}) }

    @Test
    fun answerShort() = check("answer_short") { Answers(short) }

    @Test
    fun answer() = check("answer") { Answers(typical) }

    @Test
    fun answerWide() = check("answer_wide") { Answers(wide) }

    @Test
    fun answerInflected() = check("answer_inflected", list = true) { Answers(inflected) }

    @Test
    fun answerHyphenated() = check("answer_hyphenated", list = true) { Answers(hyphenated) }

    @Test
    fun answerHyphenatedShort() {
        val answers = listOf("ex-manželka" to "ex-wife", "hokus-pokus" to "hocus-pocus")
        var shown by mutableStateOf(answers.first())
        compose.setContent { Watch { Answers(Answer(shown.first, CZECH, shown.first, listOf(shown.second))) } }
        for (answer in answers) {
            shown = answer
            compose.waitForIdle()
            assertNothingIsCut()
        }
    }

    @Test
    fun answerLong() = check("answer_long", list = true) { Answers(long) }

    @Test
    fun answerLongEnd() = check("answer_long_end", scrolled = true) { Answers(long) }

    @Test
    fun answerOthers() = check("answer_others", list = true) { Answers(typical, short, long) }

    @Test
    fun answerOthersEnd() = check("answer_others_end", scrolled = true) { Answers(typical, short, long) }

    @Test
    fun againShowsOnlyOnceItCanBeHit() {
        compose.setContent { Watch { Answers(long) } }
        val again = compose.onNodeWithText(RuntimeEnvironment.getApplication().getString(R.string.again))
        repeat(2) { compose.onRoot().performTouchInput { swipeUp(durationMillis = 100) } }
        compose.onRoot().performTouchInput { down(center) }
        again.assertIsDisplayed()
        while (again.isDisplayed()) {
            // The library adds 3 dp to each side.
            again.assertHeightIsAtLeast(42.dp)
            compose.onRoot().performTouchInput { moveBy(Offset(0f, 2.dp.toPx())) }
        }
    }

    @Test
    fun typing() = check("typing", list = true) { TypingScreen(rememberTextFieldState("relu"), listOf(typical, short, long), null, {}) }

    @Test
    fun typingNothing() {
        compose.setContent { Watch { TypingScreen(rememberTextFieldState(), emptyList(), null, {}) } }
        assertNothingIsCut()
        val hint = RuntimeEnvironment.getApplication().getString(R.string.type_hint)
        val layouts = mutableListOf<TextLayoutResult>()
        val node = compose.onNodeWithText(hint, useUnmergedTree = true).fetchSemanticsNode()
        assertTrue(node.config[SemanticsActions.GetTextLayoutResult].action!!(layouts))
        assertEquals(1, layouts.single().lineCount)
    }

    @Test
    fun typingUnknown() =
        check("typing_unknown") {
            TypingScreen(rememberTextFieldState("relucta"), emptyList(), stringResource(R.string.not_found, "relucta"), {})
        }

    @Test
    fun preparing() {
        compose.mainClock.autoAdvance = false
        check("preparing") { PreparingScreen { 0.42f } }
    }

    @Test
    fun message() = check("message") { MessageScreen(stringResource(R.string.not_recognised), {}, {}, {}) }

    @Test
    fun messageLong() =
        check("message_long") { MessageScreen(stringResource(R.string.not_found, "where is the nearest station"), {}, {}, {}) }

    @Test
    fun otherMessages() {
        val messages =
            listOf(R.string.dictation_needs_internet, R.string.no_dictation, R.string.no_dictionary)
        var shown by mutableIntStateOf(messages.first())
        compose.setContent { Watch { MessageScreen(stringResource(shown), {}, {}, {}) } }
        for (message in messages) {
            shown = message
            compose.waitForIdle()
            assertNothingIsCut()
        }
    }

    @Test
    fun ambient() = check("ambient", ambient = true) { AmbientScreen(typical) }

    @Test
    fun ambientInflected() = check("ambient_inflected", ambient = true) { AmbientScreen(inflected) }

    @Test
    fun ambientHyphenated() = check("ambient_hyphenated", ambient = true) { AmbientScreen(hyphenated) }

    @Test
    fun ambientLong() = check("ambient_long", ambient = true) { AmbientScreen(long) }

    @Test
    fun ambientBrightest() {
        var shown by mutableStateOf(brightest.first())
        compose.setContent { Watch(ambient = true) { AmbientScreen(shown) } }
        for (answer in brightest) {
            shown = answer
            compose.waitForIdle()
            assertMostlyBlack()
        }
    }

    @Test
    fun ambientStart() = check("ambient_start", ambient = true, list = true) { StartScreen(listOf(typical), {}, {}, {}) }

    @Test
    fun tile() = checkTile("tile", short)

    @Test
    fun tileInflected() = checkTile("tile_inflected", inflected)

    @Test
    fun tileHyphenated() = checkTile("tile_hyphenated", hyphenated)

    @Test
    fun tileLong() = checkTile("tile_long", long)

    @Test
    fun tileBeforeFirstWord() = checkTile("tile_first", null)

    private fun checkTile(name: String, last: Answer?) {
        assumeTrue(language == "cs")
        compose.setContent {
            AndroidView({ tileView(it, last, size, fontScale) }, Modifier.fillMaxSize().background(Color.Black))
        }
        snapshot(name)
    }

    private fun check(
        name: String,
        ambient: Boolean = false,
        list: Boolean = false,
        scrolled: Boolean = false,
        screen: @Composable () -> Unit,
    ) {
        compose.setContent { Watch(ambient, screen) }
        if (!compose.mainClock.autoAdvance) compose.mainClock.advanceTimeBy(400)
        if (scrolled) compose.onRoot().performTouchInput { swipeUp(durationMillis = 100) } else assertNothingIsCut(list)
        if (ambient) assertMostlyBlack()
        if (language == "cs") snapshot(name)
    }

    private fun snapshot(name: String) {
        val font = if (fontScale > 1) "_large" else ""
        compose.onRoot().captureRoboImage(
            "src/test/screenshots/${name}_$size$font.png",
            RoborazziOptions(recordOptions = RoborazziOptions.RecordOptions(applyDeviceCrop = true)),
        )
    }

    private fun assertMostlyBlack() {
        val screen = (compose.onRoot().fetchSemanticsNode().root as ViewRootForTest).view.drawToBitmap()
        val radius = screen.width / 2f
        var lit = 0
        var all = 0
        for (x in 0..<screen.width) {
            for (y in 0..<screen.height) {
                if (hypot(x + 0.5f - radius, y + 0.5f - radius) > radius) continue
                all++
                if (screen[x, y] and 0xFFFFFF != 0) lit++
            }
        }
        assertTrue("${100f * lit / all} % of the dimmed screen is lit", lit < 0.15f * all)
    }

    /** A [list] goes on below the screen, so only its upper half has to be readable at first. */
    private fun assertNothingIsCut(list: Boolean = false) {
        val radius = compose.onRoot().fetchSemanticsNode().size.width / 2f
        val nodes =
            compose.onAllNodes(SemanticsMatcher.keyIsDefined(SemanticsActions.GetTextLayoutResult), useUnmergedTree = true)
                .fetchSemanticsNodes()
        var lines = 0
        for (node in nodes) {
            val layouts = mutableListOf<TextLayoutResult>()
            assertTrue(node.config[SemanticsActions.GetTextLayoutResult].action!!(layouts))
            val text = layouts.single()
            val position = node.positionInRoot
            val label = "“${text.layoutInput.text}” in $language, $size dp, font $fontScale"
            // Only the texts of FitText promise to be whole.
            val whole = text.layoutInput.style.lineBreak == LineBreak.Heading
            val ends = (1..<text.lineCount).map { text.layoutInput.text[text.getLineStart(it) - 1] }
            assertFalse("$label breaks a word", ends.any { it.isLetter() || it == '-' })
            for (line in 0..<text.lineCount) {
                val bottom = position.y + text.getLineBaseline(line)
                if (list && bottom > radius) continue
                lines++
                assertFalse("$label does not fit", whole && text.isLineEllipsized(line))
                val top = bottom - 0.7f * (text.getLineBottom(line) - text.getLineTop(line))
                for (x in listOf(text.getLineLeft(line), text.getLineRight(line))) {
                    for (y in listOf(top, bottom)) {
                        val distance = hypot(position.x + x - radius, y - radius)
                        assertTrue("$label leaves the round screen by ${distance - radius} px", distance <= radius)
                    }
                }
            }
        }
        assertTrue(lines > 0)
    }

    companion object {
        @JvmStatic
        @Parameters(name = "{0} {1} dp font {2}")
        fun devices() =
            listOf("cs", "en").flatMap { language ->
                listOf(192, 227).flatMap { size -> listOf(1f, 1.24f).map { arrayOf<Any>(language, size, it) } }
            }
    }
}

private object FixedTime : TimeSource {
    @Composable override fun currentTime() = "10:09"
}

@Composable
private fun Watch(ambient: Boolean = false, screen: @Composable () -> Unit) =
    WatchTheme(ambient) { AppScaffold(timeText = { TimeText(timeSource = FixedTime) }) { screen() } }

@Composable
private fun Answers(vararg answers: Answer) =
    AnswerScreen(answers.toList(), ambient = false, R.drawable.ic_mic, {}, { _, _ -> }, {})
