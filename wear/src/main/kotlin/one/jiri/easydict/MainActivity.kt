package one.jiri.easydict

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.wear.compose.foundation.AmbientMode
import androidx.wear.compose.foundation.rememberAmbientModeManager
import androidx.wear.compose.material3.AppScaffold
import androidx.wear.tiles.TileService
import one.jiri.easydict.api.Language
import one.jiri.easydict.ui.WatchTheme

const val EXTRA_LANGUAGE = "language"

class MainActivity : ComponentActivity() {
    var tileLanguage by mutableStateOf<Language?>(null)
        private set

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) listenFromTile(intent)
        setContent {
            // Leaving the composition while the screen is dimmed would keep touches turned off for good.
            val ambient = rememberAmbientModeManager().currentAmbientMode is AmbientMode.Ambient
            WatchTheme(ambient) {
                AppScaffold { App(ambient, tileLanguage, onTileHandled = { tileLanguage = null }) }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        listenFromTile(intent)
    }

    override fun onStop() {
        super.onStop()
        TileService.getUpdater(applicationContext).requestUpdate(WordTile::class.java)
    }

    private fun listenFromTile(intent: Intent) {
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        val asked = intent.getStringExtra(EXTRA_LANGUAGE)
        tileLanguage = Language.entries.find { it.iso == asked }
    }
}
