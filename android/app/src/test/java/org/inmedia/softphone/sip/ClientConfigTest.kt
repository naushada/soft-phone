package org.inmedia.softphone.sip

import org.inmedia.softphone.settings.AccountSettings
import org.inmedia.softphone.settings.Transport
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ClientConfigTest {
    private val s = AccountSettings(username = "alice", password = "secret-pass", displayName = "Alice")

    @Test fun `account settings reach the client`() {
        val lua = ClientConfig.lua(s, "/data/account.lua")
        assertTrue(lua.startsWith("return {\n"))
        assertTrue(lua.contains("from = \"sip:in-media.duckdns.org\""))
        assertTrue(lua.contains("registrar = \"sip:in-media.duckdns.org:5080\""))
        assertTrue(lua.contains("account_file = \"/data/account.lua\""))
        assertTrue(lua.contains("display_name = \"Alice\""))
        assertTrue(lua.contains("transport=udp"))
        assertTrue(lua.contains("register_refresh_ms = 300000"))
        assertTrue(lua.contains("audio_device = \"default\""))
    }

    @Test fun `the password never goes into the file`() {
        assertFalse(ClientConfig.lua(s, "/x").contains("secret-pass"))
    }

    @Test fun `tcp and no display name`() {
        val lua = ClientConfig.lua(s.copy(transport = Transport.TCP, displayName = ""), "/x")
        assertTrue(lua.contains("transport=tcp"))
        assertTrue(lua.contains("display_name = \"alice\""))  // falls back to the user name
    }
}
