package one.jiri.easydict

import android.content.Context
import one.jiri.easydict.api.Language.CZECH
import one.jiri.easydict.api.Language.ENGLISH
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment

@RunWith(RobolectricTestRunner::class)
class RecentTest {
    private val context = RuntimeEnvironment.getApplication()
    private val recent = Recent(context)
    private val led = Answer("led", ENGLISH, "led → lead", listOf("vedl", "vést"))
    private val ice = Answer("led", CZECH, "led", listOf("ice"))

    @Test
    fun keepsTenDistinctWordsWithTheirNewestSpellingAndTranslations() {
        val words = (1..11).map { Answer("word $it", ENGLISH, "word $it", listOf("slovo $it")) }
        words.forEach(recent::add)
        val updated = words[1].copy(word = "Word 2", translations = listOf("druhé slovo"))
        recent.add(updated)
        assertEquals(listOf(updated) + words.reversed().take(9), Recent(context).all())
    }

    @Test
    fun correctionRemovesTheWrongGuessAndMovesTheChosenWordToTheFront() {
        val wrong = Answer("let", ENGLISH, "let", listOf("nechat"))
        listOf(led, ice, wrong).forEach(recent::add)
        recent.replace(wrong.copy(word = "Let"), led)
        assertEquals(listOf(led, ice), Recent(context).all())
    }

    @Test
    fun unreadableHistoryDoesNotPreventTheNextLookup() {
        val preferences = context.getSharedPreferences("recent", Context.MODE_PRIVATE)
        for (invalid in listOf("[", "[{}]", "null")) {
            preferences.edit().putString("words", invalid).apply()
            assertTrue(recent.all().isEmpty())
            recent.add(led)
            assertEquals(listOf(led), recent.all())
        }
    }
}
