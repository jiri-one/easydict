package one.jiri.easydict

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val ACTION_TRANSLATE = "one.jiri.easydict.action.TRANSLATE"

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val text = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "one.jiri.easydict/text")
        text.setMethodCallHandler { call, result ->
            if (call.method == "initialText") {
                channel = text
                result.success(sentText(intent))
            } else result.notImplemented()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        sentText(intent)?.let { channel?.invokeMethod("text", it) }
    }

    private fun sentText(intent: Intent?): Map<String, Any>? = when (intent?.action) {
        Intent.ACTION_PROCESS_TEXT -> intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)
            ?.let { mapOf("text" to it.toString()) }
        ACTION_TRANSLATE -> mapOf(
            "text" to intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString().orEmpty(),
            "translate" to true,
        )
        else -> null
    }
}
