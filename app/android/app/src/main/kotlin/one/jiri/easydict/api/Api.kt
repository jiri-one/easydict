package one.jiri.easydict.api

import org.json.JSONObject

/** The methods of LocalApi (lib/data/local_api.dart). */
class Api(private val version: String, private val translator: Translator, dictionary: () -> Dictionary) {
    private val dictionary by lazy(dictionary)

    /** [client] may cancel only its own translations. */
    fun call(client: Int, method: String, params: JSONObject): JSONObject = when (method) {
        "status" -> status()
        "lookup" -> lookup(params)
        "translate" -> translate(client, params)
        "cancel" -> cancel(client, params)
        else -> throw ApiException.badRequest("Unknown method: $method")
    }

    private fun status() = JSONObject()
        .put("api", 1)
        .put("version", version)
        .put(
            "translation",
            JSONObject()
                .put("en-cs", translator.hasModel(Language.ENGLISH))
                .put("cs-en", translator.hasModel(Language.CZECH)),
        )

    private fun lookup(params: JSONObject): JSONObject {
        val text = params.requiredText(limit = 100)
        val from = params.language("from")
        val locale = params.choice("locale", "cs", "en") ?: "en"
        return Lookup.find(dictionary, text, from).toJson(locale)
    }

    private fun translate(client: Int, params: JSONObject): JSONObject {
        val text = params.requiredText(limit = 10_000)
        val to = params.language("to")
        val from = params.language("from") ?: to?.other ?: translator.detectLanguage(text)
        if (from == to) throw ApiException.badRequest("from and to are the same language.")
        val request = params.string("request")
        if (!translator.hasModel(from)) {
            throw ApiException("model_missing", "No model to translate from ${from.iso} is on this device.")
        }
        val result = translator.translate(text, from, client, request)
            ?: throw ApiException("cancelled", "The translation was cancelled.")
        return JSONObject().put("text", result).put("from", from.iso).put("to", from.other.iso)
    }

    private fun cancel(client: Int, params: JSONObject): JSONObject {
        val request = params.string("request") ?: throw ApiException.badRequest("Missing parameter: request")
        translator.cancel(client, request)
        return JSONObject()
    }

    private fun JSONObject.requiredText(limit: Int): String {
        val text = string("text") ?: throw ApiException.badRequest("Missing parameter: text")
        if (text.length > limit) throw ApiException("too_long", "The text has over $limit characters.")
        return text
    }

    private fun JSONObject.language(name: String): Language? =
        choice(name, "en", "cs")?.let { iso -> Language.entries.single { it.iso == iso } }

    private fun JSONObject.choice(name: String, vararg values: String): String? {
        val value = string(name) ?: return null
        if (value !in values) throw ApiException.badRequest("$name must be ${values.joinToString(" or ")}.")
        return value
    }

    private fun JSONObject.string(name: String): String? = when (val value = opt(name)) {
        null, JSONObject.NULL -> null
        is String -> value
        else -> throw ApiException.badRequest("$name must be a string.")
    }
}

class ApiException(val code: String, override val message: String) : Exception(message) {
    fun toJson(): JSONObject = JSONObject().put("code", code).put("message", message)

    companion object {
        fun badRequest(message: String) = ApiException("bad_request", message)
    }
}
