package one.jiri.easydict.api

import java.io.File
import java.util.concurrent.CompletableFuture
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.rules.TemporaryFolder

/** The engine itself is native, so only what is around it. */
class TranslateTest {
    private val models = TemporaryFolder().apply { create() }
    private val translator = Translator(models.root)

    private fun <T> async(work: () -> T) = CompletableFuture.supplyAsync(work) { Thread(it).start() }
    private fun <T> CompletableFuture<T>.result(): T = get(5, TimeUnit.SECONDS)

    /** Runs until it is cancelled or [release] opens. */
    private fun start(client: Int, request: String?, release: CountDownLatch = CountDownLatch(1)): CompletableFuture<String?> {
        val started = CountDownLatch(1)
        val result = async {
            translator.inTurn(client, request) { cancel ->
                started.countDown()
                while (cancel.getInt(0) == 0 && !release.await(1, TimeUnit.MILLISECONDS)) Unit
                if (cancel.getInt(0) == 0) "done" else null
            }
        }
        assertTrue(started.await(5, TimeUnit.SECONDS))
        return result
    }

    @Test
    fun translationsWaitForEachOther() {
        val release = CountDownLatch(1)
        val first = start(1, "a", release)
        val second = async { translator.inTurn(1, "b") { "second" } }
        Thread.sleep(50)
        assertFalse(second.isDone)
        release.countDown()
        assertEquals("done", first.result())
        assertEquals("second", second.result())
    }

    @Test
    fun cancelStopsRunningAndWaitingOnesOfTheSameClient() {
        val running = start(1, "a")
        val waiting = async { translator.inTurn(1, "b") { "never" } }
        val other = async { translator.inTurn(2, "b") { "other" } }
        Thread.sleep(50)
        translator.cancel(1, "b")
        assertNull(waiting.result())
        assertFalse(running.isDone || other.isDone)
        translator.cancel(2, "a")
        Thread.sleep(50)
        assertFalse(running.isDone)
        translator.cancel(1, "a")
        assertNull(running.result())
        assertEquals("other", other.result())
    }

    @Test
    fun aFullQueueRefusesAnotherOne() {
        val jobs = List(Translator.MAX_JOBS) { async { translator.inTurn(1, "a") { cancel ->
            while (cancel.getInt(0) == 0) Thread.sleep(1)
            null
        } } }
        Thread.sleep(50)
        assertEquals("failed", assertThrows(ApiException::class.java) { translator.inTurn(1, "b") { "never" } }.code)
        translator.cancel(1, "a")
        jobs.forEach { assertNull(it.result()) }
        assertEquals("next", translator.inTurn(1, "b") { "next" })
    }

    @Test
    fun aFailureLetsTheNextOneRun() {
        assertThrows(IllegalStateException::class.java) { translator.inTurn(1, null) { error("broken") } }
        assertEquals("next", translator.inTurn(1, null) { "next" })
    }

    @Test
    fun answersToWrongRequests() {
        val api = Api("test", translator) { throw AssertionError() }
        fun error(method: String, params: String) = assertThrows(ApiException::class.java) {
            api.call(1, method, JSONObject(params))
        }.code
        assertEquals("bad_request", error("translate", """{"from": "en"}"""))
        assertEquals("bad_request", error("translate", """{"text": "a", "from": "en", "to": "en"}"""))
        assertEquals("bad_request", error("translate", """{"text": "a", "from": "en", "request": 1}"""))
        assertEquals("too_long", error("translate", """{"text": "${"a".repeat(10_001)}", "from": "en"}"""))
        assertEquals("model_missing", error("translate", """{"text": "a", "to": "en"}"""))
        assertEquals("bad_request", error("cancel", "{}"))
        assertEquals("{}", api.call(1, "cancel", JSONObject("""{"request": "nothing"}""")).toString())
    }

    @Test
    fun statusKnowsTheModels() {
        val api = Api("test", translator) { throw AssertionError() }
        fun translation() = api.call(1, "status", JSONObject()).getJSONObject("translation")
            .let { listOf(it.getBoolean("en-cs"), it.getBoolean("cs-en")) }
        assertEquals(listOf(false, false), translation())
        File(models.root, "cs-en.partial").mkdir()
        File(models.root, "en-cs").mkdir()
        assertEquals(listOf(true, false), translation())
    }
}
