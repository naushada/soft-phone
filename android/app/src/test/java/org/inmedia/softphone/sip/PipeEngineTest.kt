package org.inmedia.softphone.sip

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.io.OutputStream
import java.io.PipedInputStream
import java.io.PipedOutputStream
import java.util.concurrent.CountDownLatch
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import org.inmedia.softphone.settings.AccountSettings
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PipeEngineTest {
    /** A client that sends the given lines and records what it is sent. */
    private class FakeProcess(lines: List<String>, val hold: Boolean = false) : ClientProcess {
        val received = ByteArrayOutputStream()
        val destroyed = CountDownLatch(1)
        private val pipeOut = PipedOutputStream()
        override val events: InputStream = PipedInputStream(pipeOut)
        override val commands: OutputStream = received

        init {
            lines.forEach { pipeOut.write((it + "\n").toByteArray()) }
            if (!hold) pipeOut.close()
        }

        fun send(line: String) { pipeOut.write((line + "\n").toByteArray()); pipeOut.flush() }
        fun exit() = pipeOut.close()
        override fun destroy() { destroyed.countDown() }
        fun sent() = received.toString()
    }

    private val settings = AccountSettings(username = "alice", password = "secret pass", registerEnabled = true)
    private val events = LinkedBlockingQueue<EngineEvent>()

    private fun engine(process: FakeProcess?, networkUp: Boolean = true, onStart: (String) -> Unit = {}): PipeEngine {
        val e = PipeEngine(
            launcher = { config ->
                onStart(config)
                process ?: throw ClientMissing("the phone engine is not installed")
            },
            networkUp = { networkUp },
            accountFile = "/x/account.lua",
        )
        e.listener = { events.add(it) }
        return e
    }

    private fun next() = events.poll(5, TimeUnit.SECONDS) ?: error("no event")

    @Test fun `sends the account when asked, then reports registered`() {
        val p = FakeProcess(listOf("NEED_ACCOUNT"), hold = true)
        engine(p).register(settings)
        // wait for the ACCOUNT line to arrive, then answer like the client does
        val deadline = System.currentTimeMillis() + 5000
        while ("ACCOUNT" !in p.sent() && System.currentTimeMillis() < deadline) Thread.sleep(10)
        assertEquals("ACCOUNT alice secret pass\n", p.sent())
        p.send("REGISTERED")
        assertEquals(EngineEvent(EventKind.OK), next())
        p.exit()
    }

    @Test fun `the account is sent once even if asked twice`() {
        val p = FakeProcess(listOf("NEED_ACCOUNT", "NEED_ACCOUNT", "REGISTER_FAILED 401"))
        engine(p).register(settings)
        assertEquals(EngineEvent(EventKind.FAILED, 401, true), next())
        assertEquals(1, p.sent().lines().count { it.startsWith("ACCOUNT") })
    }

    @Test fun `failure carries the code and the network state`() {
        engine(FakeProcess(listOf("REGISTER_FAILED 408")), networkUp = false).register(settings)
        assertEquals(EngineEvent(EventKind.FAILED, 408, false), next())
    }

    @Test fun `a missing client is an error`() {
        engine(null).register(settings)
        assertEquals(EventKind.ERROR, next().kind)
    }

    @Test fun `a client that exits by itself is an error`() {
        engine(FakeProcess(emptyList())).register(settings)
        assertEquals(EventKind.ERROR, next().kind)
    }

    @Test fun `unregister sends QUIT and reports cleared`() {
        val p = FakeProcess(listOf("REGISTERED"), hold = true)
        val e = engine(p)
        e.register(settings)
        assertEquals(EventKind.OK, next().kind)
        e.unregister()
        assertEquals("QUIT\n", p.sent())
        p.exit()
        assertEquals(EngineEvent(EventKind.CLEARED), next())
    }

    @Test fun `events after a stop are not reported as results`() {
        val p = FakeProcess(emptyList(), hold = true)
        val e = engine(p)
        e.register(settings)
        e.unregister()
        p.send("REGISTER_FAILED 401")
        p.exit()
        assertEquals(EngineEvent(EventKind.CLEARED), next())
        assertTrue(events.isEmpty())
    }

    @Test fun `a new account stops the old client and starts another`() {
        val first = FakeProcess(emptyList(), hold = true)
        val second = FakeProcess(listOf("REGISTERED"), hold = true)
        val processes = ArrayDeque(listOf(first, second))
        val forgotten = intArrayOf(0)
        val e = PipeEngine({ processes.removeFirst() }, { true }, "/x", { forgotten[0]++ })
        e.listener = { events.add(it) }
        e.register(settings)
        e.register(settings.copy(port = "5060"))
        assertEquals("QUIT\n", first.sent())
        assertFalse("QUIT" in second.sent())
        assertEquals(2, forgotten[0])  // the saved login is removed before every start
        first.exit()
        val kinds = listOf(next().kind, next().kind).toSet()
        assertEquals(setOf(EventKind.CLEARED, EventKind.OK), kinds)
        second.exit()
    }

    @Test fun `the config handed to the launcher holds the account but not the password`() {
        var config = ""
        engine(FakeProcess(listOf("REGISTERED")), onStart = { config = it }).register(settings)
        next()
        assertTrue(config.contains("registrar = \"sip:in-media.duckdns.org:5080\""))
        assertFalse(config.contains("secret pass"))
    }
}
