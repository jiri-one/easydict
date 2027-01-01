package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextAlign
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import androidx.wear.compose.material3.Text
import kotlinx.coroutines.delay
import one.jiri.easydict.R

/** The first start copies the dictionary; otherwise it answers before this shows anything. */
@Composable
fun PreparingScreen(progress: () -> Float) {
    val percent by
        produceState<Int?>(null) {
            while (true) {
                delay(300)
                value = (progress() * 100).toInt()
            }
        }
    ScreenScaffold {
        Column(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterHorizontally) {
            percent?.let {
                Text(
                    stringResource(R.string.preparing),
                    textAlign = TextAlign.Center,
                    style = MaterialTheme.typography.titleLarge,
                )
                Text(stringResource(R.string.percent, it), style = MaterialTheme.typography.displayMedium)
            }
        }
    }
}
