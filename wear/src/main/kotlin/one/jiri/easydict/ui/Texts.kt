package one.jiri.easydict.ui

import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.text.modifiers.TextAutoSizeLayoutScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.LineBreak
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material3.LocalContentColor
import androidx.wear.compose.material3.MaterialTheme

/** Room for the curved clock at the top, which grows with the font. */
@Composable
fun clockHeight() = with(LocalDensity.current) { MaterialTheme.typography.arcMedium.lineHeight.toDp() } + 4.dp

/** At least 85 % of the always-on display must stay black, so its letters are only outlined. */
@Composable
fun TextStyle.outlined() = copy(drawStyle = with(LocalDensity.current) { Stroke(0.95.dp.toPx()) })

/** A shorter word fits on a line of the smallest screen even with the largest font. */
private val LONG_WORD = Regex("[\\p{L}'-]{12,}")

/** Android cuts a long word anywhere rather than after its hyphen, unless a zero-width space follows. */
fun breakable(text: String) = text.replace(LONG_WORD) { it.value.replace("-", "-\u200B") }

/** The intrinsic width alone would count on a break after every hyphen. */
fun TextLayoutResult.keepsWords(width: Int) =
    multiParagraph.intrinsics.minIntrinsicWidth <= width &&
        (1..<lineCount).none { layoutInput.text[getLineStart(it) - 1].let { end -> end.isLetter() || end == '-' } }

/** Shrinks down to 12 dp instead of being cut off by the round screen. */
@Composable
fun FitText(
    text: String,
    style: TextStyle,
    modifier: Modifier = Modifier,
    textAlign: TextAlign = TextAlign.Center,
    maxLines: Int = 1,
    color: Color = LocalContentColor.current,
) {
    val smallest = with(LocalDensity.current) { 12.dp.toSp() }
    // A fixed line height would hide that a larger font no longer fits.
    val lineHeight = (style.lineHeight.value / style.fontSize.value).em
    BasicText(
        breakable(text),
        modifier,
        style = style.copy(color = color, lineHeight = lineHeight, textAlign = textAlign, lineBreak = LineBreak.Heading),
        overflow = TextOverflow.Ellipsis,
        maxLines = maxLines,
        autoSize = WholeWords(smallest, style.fontSize),
    )
}

/** The library's own steps would rather break a long word than shrink it. */
private data class WholeWords(val smallest: TextUnit, val largest: TextUnit) : TextAutoSize {
    override fun TextAutoSizeLayoutScope.getFontSize(constraints: Constraints, text: AnnotatedString): TextUnit {
        var size = largest.value
        while (size > smallest.value) {
            val layout = performLayout(constraints, text, size.sp)
            val cut = layout.hasVisualOverflow || layout.isLineEllipsized(layout.lineCount - 1)
            if (!cut && layout.keepsWords(constraints.maxWidth)) return size.sp
            size--
        }
        return smallest
    }
}
