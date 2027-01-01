package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.FilledTonalButton
import androidx.wear.compose.material3.Icon
import androidx.wear.compose.material3.ListHeader
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import one.jiri.easydict.Answer
import one.jiri.easydict.R
import one.jiri.easydict.api.Language

@Composable
fun StartScreen(recent: List<Answer>, onListen: (Language) -> Unit, onType: () -> Unit, onOpen: (Answer) -> Unit) {
    val list = rememberTransformingLazyColumnState()
    val screen = LocalConfiguration.current.screenHeightDp.dp
    val padding = PaddingValues(top = clockHeight(), bottom = 8.dp)
    // The list takes an exact fit for something to scroll.
    val firstPage = screen - padding.calculateTopPadding() - padding.calculateBottomPadding() - 1.dp
    ScreenScaffold(list) {
        TransformingLazyColumn(state = list, contentPadding = padding) {
            item {
                Column(Modifier.height(firstPage), Arrangement.spacedBy(4.dp), Alignment.CenterHorizontally) {
                    // The round screen leaves less room for the upper one.
                    LanguageButton(Language.ENGLISH, screen * 0.7f, Modifier.weight(1f), onListen)
                    LanguageButton(Language.CZECH, screen * 0.86f, Modifier.weight(1f), onListen)
                    SmallButton(stringResource(R.string.type), onType)
                }
            }
            if (recent.isNotEmpty()) {
                item { ListHeader { Text(stringResource(R.string.recent)) } }
                items(recent) { WordRow(it) { onOpen(it) } }
            }
        }
    }
}

@Composable
private fun LanguageButton(language: Language, width: Dp, modifier: Modifier, onListen: (Language) -> Unit) {
    val content = LocalConfiguration.current.screenWidthDp.dp * 0.62f
    FilledTonalButton(
        { onListen(language) },
        modifier.width(width),
        border = ButtonDefaults.outlinedButtonBorder(enabled = true),
        contentPadding = PaddingValues(start = (width - content) / 2),
    ) {
        Icon(painterResource(R.drawable.ic_mic), contentDescription = null, Modifier.size(32.dp).padding(end = 4.dp))
        FitText(
            stringResource(language.label),
            MaterialTheme.typography.displaySmall,
            Modifier.width(content - 32.dp),
            TextAlign.Start,
        )
    }
}

val Language.label
    get() = when (this) {
        Language.ENGLISH -> R.string.english
        Language.CZECH -> R.string.czech
    }
