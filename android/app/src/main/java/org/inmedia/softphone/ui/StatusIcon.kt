package org.inmedia.softphone.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.inmedia.softphone.sip.Registration
import org.inmedia.softphone.sip.label

/** Shape and colour both say the state (SPEC.md section 4): slash, spinner, check, exclamation mark. */
@Composable
fun StatusIcon(state: Registration, modifier: Modifier = Modifier, iconSize: Dp = 28.dp) {
    val description = Modifier.semantics { contentDescription = state.label() }
    if (state is Registration.Registering) {
        CircularProgressIndicator(
            modifier.then(description).size(iconSize), color = Color(0xFFF9A825), strokeWidth = 3.dp,
        )
        return
    }
    val color = when (state) {
        is Registration.Registered -> Color(0xFF2E7D32)
        is Registration.Failed -> Color(0xFFC62828)
        else -> Color(0xFF757575)
    }
    Canvas(modifier.then(description).size(iconSize)) {
        val w = size.width
        val h = size.height
        val line = w * 0.1f
        drawCircle(color)
        when (state) {
            is Registration.Registered -> drawPath(
                Path().apply {
                    moveTo(w * .28f, h * .52f); lineTo(w * .43f, h * .67f); lineTo(w * .72f, h * .34f)
                },
                Color.White, style = Stroke(width = line, cap = StrokeCap.Round),
            )
            is Registration.Failed -> {
                drawLine(Color.White, Offset(w * .5f, h * .25f), Offset(w * .5f, h * .58f), line, StrokeCap.Round)
                drawCircle(Color.White, w * .06f, Offset(w * .5f, h * .75f))
            }
            else -> drawLine(Color.White, Offset(w * .28f, h * .72f), Offset(w * .72f, h * .28f), line, StrokeCap.Round)
        }
    }
}

/** The main screen for now: the status, which opens the settings when tapped. */
@Composable
fun MainScreen(state: Registration, onOpenSettings: () -> Unit, modifier: Modifier = Modifier) {
    Column(modifier.padding(16.dp)) {
        Row(
            Modifier.fillMaxWidth().clickable(onClick = onOpenSettings).padding(8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            StatusIcon(state)
            Text(state.label(), Modifier.weight(1f))
            Text("Settings")
        }
        Text("The list of people to call comes next.", Modifier.padding(top = 24.dp))
    }
}
