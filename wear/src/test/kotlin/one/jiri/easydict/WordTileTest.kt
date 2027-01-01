package one.jiri.easydict

import android.os.Looper
import androidx.wear.protolayout.DeviceParametersBuilders.DeviceParameters
import androidx.wear.tiles.RequestBuilders.ResourcesRequest
import androidx.wear.tiles.RequestBuilders.TileRequest
import androidx.wear.tiles.testing.TestTileClient
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf

@RunWith(RobolectricTestRunner::class)
class WordTileTest {
    @Test
    fun wearOs6GetsTheIcon() {
        val client = TestTileClient(WordTile(), Runnable::run)
        // Without a renderer version this is an older watch, which asks for the icon separately.
        val watch = DeviceParameters.Builder().setScreenWidthDp(192).setScreenHeightDp(192).build()
        val tile = client.requestTile(TileRequest.Builder().setDeviceConfiguration(watch).build())
        shadowOf(Looper.getMainLooper()).idle()
        val request = ResourcesRequest.Builder().setVersion(tile.get().resourcesVersion).setDeviceConfiguration(watch)
        val resources = client.requestTileResourcesAsync(request.build())
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(1, resources.get().idToImageMapping.size)
    }
}
