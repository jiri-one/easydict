package one.jiri.easydict

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.wear.compose.foundation.AmbientMode
import androidx.wear.compose.foundation.rememberAmbientModeManager
import androidx.wear.compose.material3.AppScaffold
import one.jiri.easydict.ui.AmbientScreen
import one.jiri.easydict.ui.WatchTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            // Leaving the composition while the screen is dimmed would keep touches turned off for good.
            val ambient = rememberAmbientModeManager().currentAmbientMode is AmbientMode.Ambient
            WatchTheme(ambient) {
                AppScaffold { AmbientScreen("reluctant", "neochotný, zdráhavý") }
            }
        }
    }
}
