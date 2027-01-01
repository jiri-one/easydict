package one.jiri.easydict

import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.util.concurrent.CompletableFuture
import one.jiri.easydict.api.Language.ENGLISH
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.util.ReflectionHelpers

@RunWith(RobolectricTestRunner::class)
class WordsTest {
    /** The previous test can still be opening it. */
    @Before
    fun forgetTheDictionary() =
        synchronized(Words) { ReflectionHelpers.setStaticField(Words::class.java, "search", null) }

    @Test
    fun retriesAFailedCopyAndSharesTheOpenedDictionary() {
        val context = RuntimeEnvironment.getApplication()
        val asset = "flutter_assets/assets/dictionary/easydict"
        val checksum = context.assets.open("$asset.sha256").bufferedReader().use { it.readText() }
        val size = context.assets.open("$asset.sqlite").use { it.available().toLong() }
        val database = context.getDatabasePath("easydict-${checksum.take(16)}.sqlite")
        val partial = File("${database.path}.api.partial")
        assertNull(Words.progress(context))
        partial.mkdirs()
        assertThrows(IOException::class.java) { Words.open(context) }
        RandomAccessFile(partial, "rw").use { it.setLength(size / 2) }
        assertEquals(0.5f, Words.progress(context))
        val first = CompletableFuture.supplyAsync { Words.open(context) }
        val second = Words.open(context)
        assertSame(first.get(), second)
        assertEquals(size, database.length())
        assertNull(Words.progress(context))
        assertTrue("neochotný" in second.answers(listOf("Reluctant."), ENGLISH).single().translations)
    }
}
