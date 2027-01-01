package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import one.jiri.easydict.R

/** Why there is no answer, seen and felt. */
@Composable
fun MessageScreen(message: String, onAgain: () -> Unit, onType: () -> Unit) {
    val haptics = LocalHapticFeedback.current
    LaunchedEffect(Unit) { haptics.performHapticFeedback(HapticFeedbackType.Reject) }
    ScreenScaffold {
        Column(Modifier.fillMaxSize().padding(top = clockHeight()), horizontalAlignment = Alignment.CenterHorizontally) {
            Column(Modifier.weight(1f), Arrangement.Center, Alignment.CenterHorizontally) {
                FitText(
                    message,
                    MaterialTheme.typography.titleLarge,
                    Modifier.weight(1f, fill = false).fillMaxWidth(0.76f),
                    maxLines = 4,
                )
                SmallButton(stringResource(R.string.type), onType)
            }
            AgainButton(R.drawable.ic_mic, onClick = onAgain)
        }
    }
}
