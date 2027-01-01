package one.jiri.easydict

import android.content.ActivityNotFoundException
import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.annotation.StringRes
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import java.io.Serializable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import one.jiri.easydict.api.Language
import one.jiri.easydict.ui.AmbientScreen
import one.jiri.easydict.ui.AnswerScreen
import one.jiri.easydict.ui.MessageScreen
import one.jiri.easydict.ui.PreparingScreen
import one.jiri.easydict.ui.StartScreen
import one.jiri.easydict.ui.TypingScreen

private sealed interface Page : Serializable {
    data object Start : Page

    data object Typing : Page

    // Not data classes, so that the same word or problem once more is asked and felt again.
    class Word(val guesses: List<String>, val language: Language, val typed: Boolean = false) : Page

    class Problem(@param:StringRes val message: Int) : Page
}

@Composable
fun App(ambient: Boolean, tileLanguage: Language? = null, onTileHandled: () -> Unit = {}) {
    val context = LocalContext.current
    val recent = remember { Recent(context) }
    var page by rememberSaveable { mutableStateOf<Page>(Page.Start) }
    var language by rememberSaveable { mutableStateOf(Language.ENGLISH) }
    var typed by rememberSaveable { mutableStateOf("") }

    val dictation = rememberLauncherForActivityResult(Dictation()) { guesses ->
        page = when {
            !guesses.isNullOrEmpty() -> Page.Word(guesses, language)
            !isOnline(context) -> Page.Problem(R.string.dictation_needs_internet)
            guesses == null -> page
            else -> Page.Problem(R.string.not_recognised)
        }
    }

    fun listen(asked: Language) {
        language = asked
        try {
            dictation.launch(asked)
        } catch (_: ActivityNotFoundException) {
            page = Page.Problem(R.string.no_dictation)
        }
    }

    fun type() {
        typed = ""
        page = Page.Typing
    }

    // The first start copies the dictionary, so it begins before anything is asked.
    ask(Unit) {}
    LaunchedEffect(tileLanguage) {
        if (tileLanguage != null) {
            onTileHandled()
            listen(tileLanguage)
        }
    }
    BackHandler(page != Page.Start) {
        page = if ((page as? Page.Word)?.typed == true) Page.Typing else Page.Start
    }

    key(page) {
        when (val current = page) {
            Page.Start ->
                StartScreen(remember { recent.all() }, ::listen, ::type) { page = Page.Word(listOf(it.word), it.language) }

            Page.Typing -> {
                val suggestions = ask(typed) { it.suggestions(typed) }?.getOrNull().orEmpty()
                TypingScreen(typed, suggestions, onText = { typed = it }) {
                    page = Page.Word(listOf(it.word), it.language, typed = true)
                }
            }

            is Page.Word -> {
                val result = ask(current) { it.answers(current.guesses, current.language) }
                val answers = result?.getOrNull()
                val answer = answers?.firstOrNull()
                val again = if (current.typed) ::type else ({ listen(current.language) })
                val read = rememberReader()
                val list = rememberTransformingLazyColumnState()
                LaunchedEffect(answer) { if (answer != null) recent.add(answer) }
                when {
                    result == null -> PreparingScreen { Words.progress(context) }
                    answers == null -> MessageScreen(stringResource(R.string.no_dictionary), again, ::type)
                    answer == null -> MessageScreen(stringResource(R.string.not_found, current.guesses.first()), again, ::type)
                    ambient -> AmbientScreen(answer)
                    else ->
                        AnswerScreen(
                            answers,
                            list,
                            if (current.typed) R.drawable.ic_keyboard else R.drawable.ic_mic,
                            again,
                            read,
                        ) { chosen ->
                            recent.replace(answer, chosen)
                            val guesses = listOf(chosen.word) + (current.guesses - chosen.word)
                            page = Page.Word(guesses, chosen.language)
                        }
                }
            }

            is Page.Problem -> MessageScreen(stringResource(current.message), { listen(language) }, ::type)
        }
    }
}

/** Null until the dictionary answers. */
@Composable
private fun <T> ask(key: Any, question: (WordSearch) -> T): Result<T>? {
    val context = LocalContext.current
    return produceState<Result<T>?>(null, key) {
        value = withContext(Dispatchers.IO) { runCatching { question(Words.open(context)) } }
    }.value
}

@Composable
private fun rememberReader(): (String, Language) -> Unit {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val speaker = remember { Speaker(context) }
    DisposableEffect(speaker) { onDispose(speaker::close) }
    return { text, language ->
        scope.launch {
            if (!speaker.speak(text, language)) {
                haptics.performHapticFeedback(HapticFeedbackType.Reject)
                val reason = if (isOnline(context)) R.string.no_voice else R.string.voice_needs_internet
                Toast.makeText(context, reason, Toast.LENGTH_SHORT).show()
            }
        }
    }
}

private fun isOnline(context: Context): Boolean {
    val network = context.getSystemService(ConnectivityManager::class.java)
    return network.getNetworkCapabilities(network.activeNetwork)
        ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
}
