package one.jiri.easydict.api

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.os.Binder
import android.os.Bundle
import android.util.Log
import org.json.JSONException
import org.json.JSONObject

/**
 * EasyDict for other applications. It runs in a process of its own, which stays
 * small and starts fast, because the application's one loads the Flutter engine.
 */
class ApiProvider : ContentProvider() {
    private val api by lazy {
        val context = context!!
        val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName.orEmpty()
        Api(version, Translator(context.getDatabasePath("translation"))) {
            Dictionary(AndroidSqlReader(dictionaryFile(context)))
        }
    }

    override fun onCreate() = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle {
        val answer = Bundle()
        try {
            answer.putString("result", api.call(Binder.getCallingUid(), method, JSONObject(arg ?: "{}")).toString())
        } catch (error: Exception) {
            val known = when (error) {
                is ApiException -> error
                is JSONException -> ApiException.badRequest("The parameters are not a JSON object.")
                else -> ApiException("failed", error.toString()).also { Log.e("EasyDict", "API call failed: $method", error) }
            }
            answer.putString("error", known.toJson().toString())
        }
        return answer
    }

    override fun getType(uri: Uri): String? = null
    override fun query(uri: Uri, columns: Array<String>?, where: String?, arguments: Array<String>?, order: String?): Cursor? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun update(uri: Uri, values: ContentValues?, where: String?, arguments: Array<String>?) = 0
    override fun delete(uri: Uri, where: String?, arguments: Array<String>?) = 0
}
