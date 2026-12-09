package org.inmedia.softphone.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.FilterChip
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp

@Composable
fun SettingsScreen(vm: SettingsViewModel, modifier: Modifier = Modifier) {
    val s = vm.settings
    var advanced by remember { mutableStateOf(false) }

    @Composable
    fun input(
        label: String, value: String, field: Field?, secret: Boolean = false,
        keyboard: KeyboardType = KeyboardType.Text, change: (AccountSettings, String) -> AccountSettings,
    ) {
        var shown by remember { mutableStateOf(false) }
        val problem = field?.let { vm.shownProblem(it) }
        OutlinedTextField(
            value = value,
            onValueChange = { text -> vm.edit(field) { change(it, text) } },
            label = { Text(label) },
            singleLine = true,
            isError = problem != null,
            supportingText = problem?.let { { Text(it) } },
            visualTransformation = if (secret && !shown) PasswordVisualTransformation() else VisualTransformation.None,
            keyboardOptions = KeyboardOptions(keyboardType = if (secret) KeyboardType.Password else keyboard),
            trailingIcon = if (secret) {
                { TextButton(onClick = { shown = !shown }) { Text(if (shown) "Hide" else "Show") } }
            } else null,
            modifier = Modifier.fillMaxWidth(),
        )
    }

    Column(
        modifier.verticalScroll(rememberScrollState()).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Text("Account", style = MaterialTheme.typography.titleLarge)
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Register to server", Modifier.weight(1f))
            Switch(checked = s.registerEnabled, onCheckedChange = vm::setRegisterEnabled)
        }
        input("Server", s.server, Field.SERVER, keyboard = KeyboardType.Uri) { a, t -> a.copy(server = t.trim()) }
        input("Username", s.username, Field.USERNAME) { a, t -> a.copy(username = t.trim()) }
        input("Password", s.password, Field.PASSWORD, secret = true) { a, t -> a.copy(password = t) }
        input("Display name", s.displayName, Field.DISPLAY_NAME) { a, t -> a.copy(displayName = t) }

        TextButton(onClick = { advanced = !advanced }) { Text(if (advanced) "Hide advanced" else "Advanced") }
        if (advanced) {
            input("Port", s.port, Field.PORT, keyboard = KeyboardType.Number) { a, t -> a.copy(port = t.trim()) }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Text("Transport")
                Transport.values().forEach { t ->
                    FilterChip(selected = s.transport == t, onClick = { vm.edit(null) { it.copy(transport = t) } },
                        label = { Text(t.name) })
                }
                // TLS stays off until the server has it (SPEC.md section 3b)
                FilterChip(selected = false, enabled = false, onClick = {}, label = { Text("TLS") })
            }
            input("Auth username (if different)", s.authUsername, Field.AUTH_USERNAME) { a, t -> a.copy(authUsername = t.trim()) }
            input("Registration expiry (s)", s.expirySeconds, Field.EXPIRY, keyboard = KeyboardType.Number) { a, t -> a.copy(expirySeconds = t.trim()) }
            input("Peer list URL", s.peerListUrl, Field.PEER_LIST_URL, keyboard = KeyboardType.Uri) { a, t -> a.copy(peerListUrl = t.trim()) }
            input("Peer list user", s.peerListUser, null) { a, t -> a.copy(peerListUser = t.trim()) }
            input("Peer list password", s.peerListPassword, null, secret = true) { a, t -> a.copy(peerListPassword = t) }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Register at app start", Modifier.weight(1f))
                Switch(checked = s.registerAtStart, onCheckedChange = { on -> vm.edit(null) { it.copy(registerAtStart = on) } })
            }
        }
    }
}
