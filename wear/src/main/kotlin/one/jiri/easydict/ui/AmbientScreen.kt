package one.jiri.easydict.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold

@Composable
fun AmbientScreen(word: String, translations: String) {
    ScreenScaffold {
        Column(Modifier.fillMaxSize(), Arrangement.Center, Alignment.CenterHorizontally) {
            OutlineText(word, MaterialTheme.typography.titleLarge)
            OutlineText(translations, MaterialTheme.typography.titleMedium)
        }
    }
}
