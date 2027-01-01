package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import one.jiri.easydict.Answer

@Composable
fun AmbientScreen(answer: Answer) {
    val screen = LocalConfiguration.current.screenHeightDp.dp
    // Thicker letters would light more than 15 % of the screen once the title takes two lines.
    val outline = if (' ' in answer.title) 0.85.dp else 1.dp
    ScreenScaffold {
        Column(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterHorizontally) {
            FitText(
                answer.title,
                MaterialTheme.typography.displaySmall.outlined(outline),
                Modifier.fillMaxWidth(0.76f),
                maxLines = 2,
            )
            Text(
                answer.translations.joinToString(),
                Modifier.fillMaxWidth(0.84f).heightIn(max = screen * 0.3f),
                textAlign = TextAlign.Center,
                overflow = TextOverflow.Ellipsis,
                style = MaterialTheme.typography.labelLarge.outlined(outline),
            )
        }
    }
}
