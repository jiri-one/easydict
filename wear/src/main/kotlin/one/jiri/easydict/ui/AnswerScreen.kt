package one.jiri.easydict.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.scrollable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberOverscrollEffect
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.LinkAnnotation
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextLinkStyles
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withLink
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.material3.ListHeader
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import one.jiri.easydict.Answer
import one.jiri.easydict.R
import one.jiri.easydict.api.Language

@Composable
fun AnswerScreen(
    answers: List<Answer>,
    ambient: Boolean,
    @DrawableRes againIcon: Int,
    onAgain: () -> Unit,
    onRead: (String, Language) -> Unit,
    onChoose: (Answer) -> Unit,
) {
    val answer = answers.first()
    val list = rememberTransformingLazyColumnState()
    if (ambient) return AmbientScreen(answer)

    val gap = 4.dp
    val screen = LocalConfiguration.current.screenHeightDp.dp
    val titleStyle = MaterialTheme.typography.titleLarge.copy(fontWeight = FontWeight.Bold)
    ScreenScaffold(
        list,
        edgeButton = {
            // A swipe that starts on the button has to scroll the list too.
            val scroll = Modifier.scrollable(list, Orientation.Vertical, rememberOverscrollEffect(), reverseDirection = true)
            AgainButton(againIcon, Modifier.hiddenUntilReadable().then(scroll), onAgain)
        },
        contentPadding = PaddingValues(top = clockHeight()),
        edgeButtonSpacing = 8.dp,
    ) { padding ->
        val titleWidth = screen * 0.6f
        val measurer = rememberTextMeasurer()
        val titleHeight = with(LocalDensity.current) {
            val constraints = Constraints(maxWidth = titleWidth.roundToPx())
            val title = breakable(answer.title)
            val lines = measurer.measure(title, titleStyle, constraints = constraints).lineCount
            // A single word shrinks into one line.
            val most = if (title.any { it in " \u200B" }) 2 else 1
            titleStyle.lineHeight.toDp() * minOf(lines, most)
        }
        val left = screen - padding.calculateTopPadding() - padding.calculateBottomPadding() - titleHeight - gap
        val translations = translations(answer, onRead)
        TransformingLazyColumn(
            state = list,
            contentPadding = padding,
            verticalArrangement = Arrangement.spacedBy(gap, Alignment.CenterVertically),
        ) {
            item {
                FitText(
                    answer.title,
                    titleStyle,
                    Modifier.width(titleWidth).clickable { onRead(answer.headword, answer.language) },
                    maxLines = 2,
                )
            }
            item {
                val width = screen * 0.86f
                Text(
                    translations,
                    Modifier.width(width),
                    textAlign = TextAlign.Center,
                    style = largestFitting(translations, width, left),
                )
            }
            if (answers.size > 1) {
                item { ListHeader { Text(stringResource(R.string.or)) } }
                items(answers.drop(1)) { WordRow(it, onChoose) }
            }
        }
    }
}

/** The library shows an empty button where there is no room for its label. */
private fun Modifier.hiddenUntilReadable() = layout { measurable, constraints ->
    val button = measurable.measure(constraints)
    layout(button.width, button.height) { if (button.height >= 48.dp.roundToPx()) button.place(0, 0) }
}

private fun translations(answer: Answer, onRead: (String, Language) -> Unit): AnnotatedString = buildAnnotatedString {
    val styles = TextLinkStyles(pressedStyle = SpanStyle(background = Surface))
    answer.translations.forEachIndexed { index, translation ->
        if (index > 0) append(", ")
        withLink(LinkAnnotation.Clickable(translation, styles) { onRead(translation, answer.language.other) }) {
            append(breakable(translation))
        }
    }
}

/** The largest style that fits without breaking a word, or the smallest one, which then scrolls. */
@Composable
private fun largestFitting(text: AnnotatedString, width: Dp, height: Dp): TextStyle {
    val measurer = rememberTextMeasurer()
    val density = LocalDensity.current
    val typography = MaterialTheme.typography
    return remember(text, width, height, density) {
        val (maxWidth, maxHeight) = with(density) { width.roundToPx() to height.roundToPx() }
        listOf(typography.displayLarge, typography.displayMedium, typography.displaySmall).firstOrNull { style ->
            val layout = measurer.measure(text, style, constraints = Constraints(maxWidth = maxWidth))
            layout.size.height < maxHeight && layout.keepsWords(maxWidth)
        } ?: typography.labelLarge
    }
}
