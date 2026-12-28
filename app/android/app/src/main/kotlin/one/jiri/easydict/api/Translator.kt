package one.jiri.easydict.api

import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.withLock

/** Translates with the models that lib/data/offline_translation.dart keeps in [directory]. */
class Translator(private val directory: File) {
    private class Job(val client: Int, val request: String?) {
        /** An int for the engine. */
        val cancel: ByteBuffer = ByteBuffer.allocateDirect(Int.SIZE_BYTES)
        val isCancelled get() = cancel.getInt(0) != 0
    }

    /** The first one runs, the others wait: one translation uses all the cores. */
    private val jobs = ArrayDeque<Job>()
    private val lock = ReentrantLock()
    private val changed = lock.newCondition()

    fun hasModel(from: Language) = folder(from).isDirectory

    fun detectLanguage(text: String): Language =
        if (TranslationEngine.detectLanguage(cString(text)) == 0) Language.ENGLISH else Language.CZECH

    /** Null when cancelled. */
    fun translate(text: String, from: Language, client: Int, request: String?): String? =
        inTurn(client, request) { cancel ->
            TranslationEngine.translate(folder(from).path.toByteArray(), cString(text), cancel)?.toString(Charsets.UTF_8)
        }

    fun cancel(client: Int, request: String) = lock.withLock {
        jobs.filter { it.client == client && it.request == request }.forEach { it.cancel.putInt(0, 1) }
        changed.signalAll()
    }

    internal fun inTurn(client: Int, request: String?, translate: (cancel: ByteBuffer) -> String?): String? {
        val job = Job(client, request)
        try {
            lock.withLock {
                // Each one keeps a binder thread, and lookups need some too.
                if (jobs.size == MAX_JOBS) throw ApiException("failed", "Too many translations are waiting.")
                jobs.add(job)
                while (jobs.first() !== job && !job.isCancelled) changed.await()
            }
            if (job.isCancelled) return null
            val result = translate(job.cancel)
            if (job.isCancelled) return null
            return result ?: throw IOException("The translation failed.")
        } finally {
            lock.withLock {
                jobs.remove(job)
                changed.signalAll()
            }
        }
    }

    private fun folder(from: Language) = File(directory, "${from.iso}-${from.other.iso}")

    private fun cString(text: String) = text.replace('\u0000', ' ').toByteArray()

    internal companion object {
        const val MAX_JOBS = 8
    }
}

/** app/translator/jni.cpp */
internal object TranslationEngine {
    init {
        System.loadLibrary("easydict_translate")
    }

    /** 0 English, 1 Czech */
    @JvmStatic
    external fun detectLanguage(text: ByteArray): Int

    /** Null when cancelled. Opening the model costs little, so nothing stays in memory after it. */
    @JvmStatic
    external fun translate(directory: ByteArray, text: ByteArray, cancel: ByteBuffer): ByteArray?
}
