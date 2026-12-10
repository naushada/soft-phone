package org.inmedia.softphone.sip

import org.inmedia.softphone.settings.AccountSettings
import org.inmedia.softphone.settings.Transport

/**
 * The Lua file `sip-client -c FILE` reads (stun repo, docs/configuration.md). Every value
 * comes from validated settings, so none can hold a quote or a backslash.
 */
object ClientConfig {
    const val LOCAL_SIP_PORT = 5090

    fun lua(s: AccountSettings, accountFile: String): String {
        val transport = if (s.transport == Transport.TCP) "tcp" else "udp"
        val name = s.effectiveDisplayName
        return buildString {
            appendLine("return {")
            appendLine("  from = \"sip:${s.server}\",")
            appendLine("  registrar = \"sip:${s.server}:${s.port}\",")
            appendLine("  account_file = \"$accountFile\",")
            if (name.isNotEmpty()) appendLine("  display_name = \"$name\",")
            appendLine("  local_url = \"sip:0.0.0.0:$LOCAL_SIP_PORT;transport=$transport\",")
            appendLine("  register_refresh_ms = ${s.expirySeconds.toInt() * 1000},")
            appendLine("  stun_enabled = true,")
            appendLine("  stun_server = \"stun.l.google.com:19302\",")
            appendLine("  rtp_port_min = 30000,")
            appendLine("  rtp_port_max = 40000,")
            appendLine("  audio_device = \"default\",")
            appendLine("  auto_answer = false,")
            appendLine("  ring_timeout_ms = 30000,")
            appendLine("  log_hex = false,")
            appendLine("  log_level = { sip = \"notice\", rtp = \"warning\", audio = \"warning\", client = \"notice\" },")
            appendLine("}")
        }
    }
}
