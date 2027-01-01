package one.jiri.easydict.ui

import androidx.annotation.DrawableRes
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.wear.compose.foundation.lazy.TransformingLazyColumnItemScope
import androidx.wear.compose.material3.ButtonDefaults
import androidx.wear.compose.material3.CompactButton
import androidx.wear.compose.material3.EdgeButton
import androidx.wear.compose.material3.FilledTonalButton
import androidx.wear.compose.material3.Icon
import androidx.wear.compose.material3.MaterialTheme
import androidx.wear.compose.material3.Text
import one.jiri.easydict.Answer
import one.jiri.easydict.R

@Composable
fun AgainButton(@DrawableRes icon: Int, modifier: Modifier = Modifier, onClick: () -> Unit) {
    EdgeButton(onClick, modifier) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(painterResource(icon), contentDescription = null, Modifier.size(28.dp).padding(end = 4.dp))
            FitText(stringResource(R.string.again), MaterialTheme.typography.titleLarge)
        }
    }
}

@Composable
fun SmallButton(label: String, onClick: () -> Unit) {
    CompactButton(
        onClick,
        colors = ButtonDefaults.outlinedButtonColors(),
        border = ButtonDefaults.outlinedButtonBorder(enabled = true),
    ) {
        FitText(label, MaterialTheme.typography.labelMedium)
    }
}

@Composable
fun TransformingLazyColumnItemScope.WordRow(answer: Answer, onClick: () -> Unit) {
    FilledTonalButton(
        onClick,
        Modifier.fillMaxWidth(0.94f).minimumVerticalContentPadding(ButtonDefaults.minimumVerticalListContentPadding),
        secondaryLabel = {
            Text(answer.translations.joinToString(), maxLines = 1, overflow = TextOverflow.Ellipsis)
        },
    ) {
        Text(
            answer.title,
            style = MaterialTheme.typography.titleLarge,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}
