package one.jiri.easydict.api

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import java.io.IOException
import kotlin.concurrent.thread

/** Copies the new database right after an update, not during the first lookup. */
class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        thread {
            try {
                dictionaryFile(context)
            } catch (error: IOException) {
                Log.w("EasyDict", "The first lookup has to copy the dictionary.", error)
            } finally {
                pending.finish()
            }
        }
    }
}
