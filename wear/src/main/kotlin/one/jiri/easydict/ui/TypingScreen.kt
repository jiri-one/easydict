package one.jiri.easydict.ui

import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumn
import androidx.wear.compose.foundation.lazy.items
import androidx.wear.compose.foundation.lazy.rememberTransformingLazyColumnState
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.ScreenScaffold
import one.jiri.easydict.Answer
import one.jiri.easydict.R

/** The system keyboard covers the whole screen, the suggestions are seen once it is closed. */
@Composable
fun TypingScreen(
    text: String,
    suggestions: List<Answer>,
    problem: String?,
    onText: (String) -> Unit,
    onOpen: (Answer) -> Unit,
) {
    val list = rememberTransformingLazyColumnState()
    val field = remember { FocusRequester() }
    val haptics = LocalHapticFeedback.current
    var confirmed by rememberSaveable { mutableStateOf(false) }
    LaunchedEffect(Unit) { if (text.isEmpty()) field.requestFocus() }
    LaunchedEffect(confirmed, problem) {
        if (confirmed && problem != null) {
            haptics.performHapticFeedback(HapticFeedbackType.Reject)
            confirmed = false
        }
    }
    ScreenScaffold(list, contentPadding = PaddingValues(top = clockHeight() + 4.dp)) { padding ->
        TransformingLazyColumn(state = list, contentPadding = padding) {
            item {
                BasicTextField(
                    text,
                    {
                        // Not remember(text), because the last letters can come together with Done.
                        confirmed = false
                        onText(it)
                    },
                    Modifier.fillMaxWidth(0.72f).focusRequester(field),
                    textStyle = MaterialTheme.typography.titleLarge.copy(Color.White, textAlign = TextAlign.Center),
                    keyboardOptions =
                        KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions {
                        confirmed = true
                        defaultKeyboardAction(ImeAction.Done)
                    },
                    singleLine = true,
                    cursorBrush = SolidColor(Color.White),
                    decorationBox = { input ->
                        Box(
                            Modifier.border(1.dp, Outline, CircleShape).heightIn(48.dp).padding(horizontal = 16.dp),
                            Alignment.Center,
                        ) {
                            if (text.isEmpty()) {
                                FitText(stringResource(R.string.type_hint), MaterialTheme.typography.bodyLarge, color = Muted)
                            }
                            input()
                        }
                    },
                )
            }
            if (problem != null) {
                item {
                    FitText(
                        problem,
                        MaterialTheme.typography.titleMedium,
                        Modifier.fillMaxWidth(0.8f).padding(top = 12.dp),
                        maxLines = 4,
                    )
                }
            }
            items(suggestions) { WordRow(it, onOpen) }
        }
    }
}
