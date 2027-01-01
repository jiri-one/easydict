package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import one.jiri.easydict.Answer

@Composable
fun AmbientScreen(answer: Answer) {
    ScreenScaffold {
        Column(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterHorizontally) {
            FitText(answer.title, MaterialTheme.typography.displaySmall.outlined(), Modifier.fillMaxWidth(0.76f))
            Text(
                answer.translations.joinToString(),
                Modifier.fillMaxWidth(0.84f),
                textAlign = TextAlign.Center,
                overflow = TextOverflow.Ellipsis,
                maxLines = 3,
                style = MaterialTheme.typography.labelLarge.outlined(),
            )
        }
    }
}
