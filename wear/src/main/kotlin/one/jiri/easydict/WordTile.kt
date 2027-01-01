package one.jiri.easydict

import android.content.ComponentName
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.wear.protolayout.ActionBuilders.launchAction
import androidx.wear.protolayout.ActionBuilders.stringExtra
import androidx.wear.protolayout.DimensionBuilders.dp
import androidx.wear.protolayout.DimensionBuilders.expand
import androidx.wear.protolayout.LayoutElementBuilders.HORIZONTAL_ALIGN_CENTER
import androidx.wear.protolayout.LayoutElementBuilders.LayoutElement
import androidx.wear.protolayout.TimelineBuilders.Timeline
import androidx.wear.protolayout.layout.androidImageResource
import androidx.wear.protolayout.layout.column
import androidx.wear.protolayout.layout.imageResource
import androidx.wear.protolayout.layout.spacer
import androidx.wear.protolayout.material3.ColorScheme
import androidx.wear.protolayout.material3.MaterialScope
import androidx.wear.protolayout.material3.Typography.BODY_LARGE
import androidx.wear.protolayout.material3.Typography.BODY_SMALL
import androidx.wear.protolayout.material3.Typography.DISPLAY_SMALL
import androidx.wear.protolayout.material3.Typography.TITLE_LARGE
import androidx.wear.protolayout.material3.Typography.TITLE_MEDIUM
import androidx.wear.protolayout.material3.button
import androidx.wear.protolayout.material3.buttonGroup
import androidx.wear.protolayout.material3.icon
import androidx.wear.protolayout.material3.primaryLayout
import androidx.wear.protolayout.material3.text
import androidx.wear.protolayout.modifiers.LayoutModifier
import androidx.wear.protolayout.modifiers.clickable
import androidx.wear.protolayout.modifiers.contentDescription
import androidx.wear.protolayout.modifiers.padding
import androidx.wear.protolayout.types.argb
import androidx.wear.protolayout.types.layoutString
import androidx.wear.tiles.Material3TileService
import androidx.wear.tiles.RequestBuilders.TileRequest
import androidx.wear.tiles.TileBuilders.Tile
import androidx.wear.tiles.tile
import one.jiri.easydict.api.Language
import one.jiri.easydict.ui.Muted
import one.jiri.easydict.ui.breakable
import one.jiri.easydict.ui.label

private val White = Color.White.toArgb().argb
private val Black = Color.Black.toArgb().argb

val TileColors = ColorScheme(primary = White, onPrimary = Black)

class WordTile : Material3TileService(allowDynamicTheme = false, defaultColorScheme = TileColors) {
    override suspend fun MaterialScope.tileResponse(requestParams: TileRequest): Tile {
        val timeline = Timeline.fromLayoutElement(tileLayout(Recent(context).all().firstOrNull()))
        // Without a version the library sends no icon to Wear OS 6.
        return tile(timeline, resourcesVersion = "1")
    }
}

fun MaterialScope.tileLayout(last: Answer?): LayoutElement {
    // A second line of translations would push the buttons off the 192 dp screen.
    val (large, lines) = if (deviceConfiguration.screenHeightDp < 225) TITLE_LARGE to 1 else DISPLAY_SMALL to 2
    val word =
        if (last == null) {
            arrayOf(line(context.getString(R.string.tile_first), large))
        } else {
            arrayOf(line(last.headword, large), line(breakable(last.translations.joinToString()), BODY_LARGE, lines = lines))
        }
    return primaryLayout(
        titleSlot = { line(context.getString(if (last == null) R.string.app_name else R.string.recent), BODY_SMALL, Muted) },
        mainSlot = {
            column(
                *word,
                spacer(height = dp(6f)),
                buttonGroup(height = dp(52f)) { Language.entries.forEach { buttonGroupItem { listenButton(it) } } },
                width = expand(),
            )
        },
    )
}

// The library's default colour ignores the scheme above.
private fun MaterialScope.line(text: String, typography: Int, color: Color = Color.White, lines: Int = 1) =
    text(text.layoutString, typography = typography, color = color.toArgb().argb, maxLines = lines)

private fun MaterialScope.listenButton(language: Language) =
    button(
        onClick = clickable(
            launchAction(
                ComponentName(context, MainActivity::class.java),
                mapOf(EXTRA_LANGUAGE to stringExtra(language.iso)),
            )
        ),
        modifier = LayoutModifier.contentDescription(context.getString(language.label)),
        width = expand(),
        height = expand(),
        horizontalAlignment = HORIZONTAL_ALIGN_CENTER,
        contentPadding = padding(0f),
        iconContent = { icon(imageResource(androidImageResource(R.drawable.ic_mic))) },
        labelContent = { text((if (language == Language.ENGLISH) "EN" else "CZ").layoutString, typography = TITLE_MEDIUM) },
    )
