package org.inmedia.softphone.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ValidatorTest {
    private val good = AccountSettings(username = "alice", password = "secret")

    private fun problems(s: AccountSettings) = Validator.validate(s)

    @Test fun `defaults need only a username and password`() {
        assertTrue(problems(good).isEmpty())
        assertEquals(setOf(Field.USERNAME, Field.PASSWORD), problems(AccountSettings()).keys)
    }

    @Test fun `server is a bare host name`() {
        for (bad in listOf("", "http://in-media.duckdns.org", "host:5080", "a b", "-a.com", "a..com")) {
            assertTrue(bad, Field.SERVER in problems(good.copy(server = bad)))
        }
        assertTrue(problems(good.copy(server = "pbx.example.org")).isEmpty())
    }

    @Test fun `username is lower case`() {
        for (bad in listOf("", "Alice", "al ice", "a".repeat(65), "a@b")) {
            assertTrue(bad, Field.USERNAME in problems(good.copy(username = bad)))
        }
        assertTrue(problems(good.copy(username = "3fa9c01b")).isEmpty())
    }

    @Test fun `password follows the pipe protocol`() {
        for (bad in listOf("", "x".repeat(65), "caf\u00e9", "tab\there")) {
            assertTrue(bad, Field.PASSWORD in problems(good.copy(password = bad)))
        }
        assertTrue(problems(good.copy(password = "a pass phrase!", )).isEmpty())
        assertTrue(problems(good.copy(password = "x".repeat(64))).isEmpty())
    }

    @Test fun `port and expiry ranges`() {
        for (bad in listOf("", "0", "65536", "x", "-1")) {
            assertTrue(bad, Field.PORT in problems(good.copy(port = bad)))
        }
        for (bad in listOf("", "59", "3601", "x")) {
            assertTrue(bad, Field.EXPIRY in problems(good.copy(expirySeconds = bad)))
        }
        assertTrue(problems(good.copy(port = "65535", expirySeconds = "60")).isEmpty())
        assertTrue(problems(good.copy(expirySeconds = "3600")).isEmpty())
    }

    @Test fun `peer list address is https only`() {
        for (bad in listOf("", "http://in-media.duckdns.org/peers.txt", "in-media.duckdns.org/peers.txt")) {
            assertTrue(bad, Field.PEER_LIST_URL in problems(good.copy(peerListUrl = bad)))
        }
    }

    @Test fun `display name and auth username are optional but checked`() {
        assertNull(problems(good.copy(displayName = "")).get(Field.DISPLAY_NAME))
        assertTrue(Field.DISPLAY_NAME in problems(good.copy(displayName = "a\"b")))
        assertTrue(Field.DISPLAY_NAME in problems(good.copy(displayName = "x".repeat(33))))
        assertTrue(Field.AUTH_USERNAME in problems(good.copy(authUsername = "Bob")))
    }

    @Test fun `effective names fall back to the username`() {
        assertEquals("alice", good.effectiveDisplayName)
        assertEquals("alice", good.effectiveAuthUsername)
        assertEquals("Alice", good.copy(displayName = "Alice").effectiveDisplayName)
    }
}
