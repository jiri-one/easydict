package one.jiri.easydict

import android.content.ActivityNotFoundException
import android.content.Context
import android.net.ConnectivityManager
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.annotation.StringRes
import androidx.compose.foundation.text.input.clearText
import androidx.compose.foundation.text.input.rememberTextFieldState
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
import androidx.lifecycle.compose.LifecycleResumeEffect
import java.io.IOException
import java.io.Serializable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import one.jiri.easydict.api.Language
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

    class Problem(@param:StringRes val message: Int, val language: Language) : Page
}

@Composable
fun App(ambient: Boolean, tileLanguage: Language?, onTileHandled: () -> Unit) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val recent = remember { Recent(context) }
    val speaker = remember { Speaker(context) }
    var page by rememberSaveable { mutableStateOf<Page>(Page.Start) }
    var language by rememberSaveable { mutableStateOf(Language.ENGLISH) }
    val typed = rememberTextFieldState()
    // Inside key(page) these would be lost, because a restored page is another object.
    var chosen by rememberSaveable { mutableStateOf("") }
    var felt by rememberSaveable { mutableStateOf(false) }
    var ready by remember { mutableStateOf(false) }

    fun show(next: Page) {
        if (next === page) return
        page = next
        // Not left to rememberSaveable(page), because the system can save the app before the next frame.
        chosen = ""
        felt = false
    }

    val dictation = rememberLauncherForActivityResult(Dictation()) { guesses ->
        show(
            when {
                !guesses.isNullOrEmpty() -> Page.Word(guesses, language)
                // Google can recognise English offline, so closing it says nothing about the network.
                guesses == null && (language == Language.ENGLISH || isOnline(context)) -> page
                isOnline(context) -> Page.Problem(R.string.not_recognised, language)
                else -> Page.Problem(R.string.dictation_needs_internet, language)
            },
        )
    }

    LifecycleResumeEffect(Unit) {
        ready = true
        onPauseOrDispose { ready = false }
    }

    fun listen(asked: Language) {
        // A second quick tap would open another dictation over the first one.
        if (!ready) return
        ready = false
        speaker.stop()
        language = asked
        try {
            dictation.launch(asked)
        } catch (_: ActivityNotFoundException) {
            ready = true
            show(Page.Problem(R.string.no_dictation, asked))
        }
    }

    fun type() {
        typed.clearText()
        show(Page.Typing)
    }

    fun feelOnce() {
        if (!felt) haptics.performHapticFeedback(HapticFeedbackType.Reject)
        felt = true
    }

    DisposableEffect(speaker) { onDispose(speaker::close) }
    // The first start copies the dictionary, so it begins before anything is asked.
    ask(Unit) {}
    LaunchedEffect(tileLanguage, ready) {
        if (tileLanguage != null && ready) {
            onTileHandled()
            listen(tileLanguage)
        }
    }
    BackHandler(page != Page.Start) {
        show(if ((page as? Page.Word)?.typed == true) Page.Typing else Page.Start)
    }

    key(page) {
        when (val current = page) {
            Page.Start ->
                StartScreen(remember { recent.all() }, ::listen, ::type) { show(Page.Word(listOf(it.word), it.language)) }

            Page.Typing -> {
                val text = typed.text.toString()
                val result = ask(text) { it.suggestions(text) }
                val suggestions = result?.getOrNull()
                val problem = when {
                    result?.isFailure == true -> stringResource(R.string.no_dictionary)
                    text.isNotBlank() && suggestions?.isEmpty() == true -> stringResource(R.string.not_found, text.trim())
                    else -> null
                }
                TypingScreen(typed, suggestions.orEmpty(), problem) {
                    show(Page.Word(listOf(it.word), it.language, typed = true))
                }
            }

            is Page.Word -> {
                val again = if (current.typed) ::type else ({ listen(current.language) })
                WordPage(current, chosen, ambient, recent, speaker, ::feelOnce, again, ::type) {
                    speaker.stop()
                    chosen = it
                }
            }

            is Page.Problem ->
                MessageScreen(stringResource(current.message), ::feelOnce, { listen(current.language) }, ::type)
        }
    }
}

@Composable
private fun WordPage(
    page: Page.Word,
    chosen: String,
    ambient: Boolean,
    recent: Recent,
    speaker: Speaker,
    onFailure: () -> Unit,
    onAgain: () -> Unit,
    onType: () -> Unit,
    onChoose: (String) -> Unit,
) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val result = ask(page) { it.answers(page.guesses, page.language) }
    val answers = result?.getOrNull()?.sortedBy { it.word != chosen }
    val answer = answers?.firstOrNull()

    fun read(text: String, language: Language) {
        scope.launch {
            if (!speaker.speak(text, language)) {
                haptics.performHapticFeedback(HapticFeedbackType.Reject)
                val reason = if (isOnline(context)) R.string.no_voice else R.string.voice_needs_internet
                Toast.makeText(context, reason, Toast.LENGTH_SHORT).show()
            }
        }
    }

    LaunchedEffect(answer) { if (answer != null) recent.add(answer) }
    when {
        result == null -> PreparingScreen { Words.progress(context) }
        answers == null -> MessageScreen(stringResource(R.string.no_dictionary), onFailure, onAgain, onType)
        answer == null -> MessageScreen(stringResource(R.string.not_found, page.guesses.first()), onFailure, onAgain, onType)
        else -> key(answer) {
            val icon = if (page.typed) R.drawable.ic_keyboard else R.drawable.ic_mic
            AnswerScreen(answers, ambient, icon, onAgain, ::read) {
                recent.replace(answer, it)
                onChoose(it.word)
            }
        }
    }
}

/** Null until the dictionary answers, a failure when it does not fit in the watch. */
@Composable
private fun <T> ask(input: Any, question: (WordSearch) -> T): Result<T>? = key(input) {
    val context = LocalContext.current
    produceState<Result<T>?>(null) {
        value = withContext(Dispatchers.IO) {
            runCatching { question(Words.open(context)) }.onFailure { if (it !is IOException) throw it }
        }
    }.value
}

internal fun isOnline(context: Context) =
    context.getSystemService(ConnectivityManager::class.java).activeNetwork != null
