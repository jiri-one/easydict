package one.jiri.easydict.ui

import androidx.compose.runtime.Composable
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.lifecycle.Lifecycle.State.STARTED
import androidx.lifecycle.compose.LocalLifecycleOwner

/** Silent behind another app, where the system would not save that the failure was already felt. */
@Composable
fun rejectWhenSeen(): () -> Unit {
    val haptics = LocalHapticFeedback.current
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    return {
        if (lifecycle.currentState.isAtLeast(STARTED)) haptics.performHapticFeedback(HapticFeedbackType.Reject)
    }
}
