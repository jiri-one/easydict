package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import one.jiri.easydict.R

@Composable
fun MessageScreen(message: String, onShown: () -> Unit, onAgain: () -> Unit, onType: () -> Unit) {
    // A LaunchedEffect would come only after the frame, when another app can already be in front.
    SideEffect(onShown)
    ScreenScaffold {
        Column(Modifier.fillMaxSize().padding(top = clockHeight()), horizontalAlignment = Alignment.CenterHorizontally) {
            Column(Modifier.weight(1f), Arrangement.Center, Alignment.CenterHorizontally) {
                FitText(
                    message,
                    MaterialTheme.typography.titleLarge,
                    Modifier.weight(1f, fill = false).fillMaxWidth(0.76f),
                    maxLines = 4,
                )
                TypeButton(onType)
            }
            AgainButton(R.drawable.ic_mic, onClick = onAgain)
        }
    }
}
