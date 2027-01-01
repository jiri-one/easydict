package one.jiri.easydict

import android.content.Intent
import android.os.Bundle
import androidx.core.view.descendants
import one.jiri.easydict.api.Language
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class MainActivityTest {
    private val app = RuntimeEnvironment.getApplication()
    private val tile = Intent(app, MainActivity::class.java).putExtra(EXTRA_LANGUAGE, "cs")

    @Test
    fun eachTileButtonAsksForItsOwnLanguage() {
        val buttons = tileView(app, null).descendants.filter { it.hasOnClickListeners() }.toList()
        assertEquals(Language.entries.size, buttons.size)
        for ((button, language) in buttons.zip(Language.entries)) {
            button.performClick()
            val intent = shadowOf(app).nextStartedActivity
            assertEquals(MainActivity::class.java.name, intent.component!!.className)
            val activity = Robolectric.buildActivity(MainActivity::class.java, intent).create()
            assertEquals(language, activity.get().tileLanguage)
            activity.destroy()
        }
    }

    @Test
    fun leavingTheAppRefreshesTheTile() {
        Robolectric.buildActivity(MainActivity::class.java).create().start().resume().pause().stop().destroy()
        assertEquals("androidx.wear.tiles.action.REQUEST_TILE_UPDATE", shadowOf(app).broadcastIntents.single().action)
    }

    @Test
    fun onlyAFreshTapOnTheTileStartsTheDictation() {
        val saved = Bundle()
        Robolectric.buildActivity(MainActivity::class.java, tile).create().saveInstanceState(saved).destroy()
        val recreated = Robolectric.buildActivity(MainActivity::class.java, tile).create(saved)
        assertNull(recreated.get().tileLanguage)
        recreated.destroy()

        val history = Intent(tile).addFlags(Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY)
        val activity = Robolectric.buildActivity(MainActivity::class.java, history).create()
        assertNull(activity.get().tileLanguage)
        activity.newIntent(tile)
        assertEquals(Language.CZECH, activity.get().tileLanguage)
        activity.newIntent(Intent(tile).putExtra(EXTRA_LANGUAGE, "xx"))
        assertNull(activity.get().tileLanguage)
        activity.destroy()
    }
}
