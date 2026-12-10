package org.inmedia.softphone.sip

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.inmedia.softphone.settings.AccountSettings
import org.junit.Assert.assertEquals
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RegistrationControllerTest {
    private class FakeEngine : SipEngine {
        override var listener: ((EngineEvent) -> Unit)? = null
        var registers = 0
        var unregisters = 0
        override fun register(settings: AccountSettings) { registers++ }
        override fun unregister() { unregisters++ }
        fun send(kind: EventKind, code: Int = 0, networkUp: Boolean = true) =
            listener!!.invoke(EngineEvent(kind, code, networkUp))
    }

    private val on = AccountSettings(username = "alice", password = "secret", registerEnabled = true)

    private fun TestScope.setup(): Pair<FakeEngine, RegistrationController> {
        val engine = FakeEngine()
        return engine to RegistrationController(engine, this)
    }

    @Test fun `registers and shows registered`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        assertEquals(Registration.Registering, c.state.value)
        engine.send(EventKind.OK); runCurrent()
        assertEquals(Registration.Registered("in-media.duckdns.org"), c.state.value)
        assertEquals(1, engine.registers)
    }

    @Test fun `wrong password is shown`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.FAILED, 401); runCurrent()
        assertEquals(Registration.Failed(FailReason.BAD_CREDENTIALS, 401), c.state.value)
    }

    @Test fun `the client's own retry can turn a failure into success`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.FAILED, 0); runCurrent()
        assertEquals(Registration.Failed(FailReason.UNREACHABLE, 0), c.state.value)
        engine.send(EventKind.OK); runCurrent()
        assertEquals(Registration.Registered("in-media.duckdns.org"), c.state.value)
        assertEquals(1, engine.registers)  // the app did not register again itself
    }

    @Test fun `no network is told apart`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.FAILED, 0, networkUp = false); runCurrent()
        assertEquals(Registration.Failed(FailReason.NO_NETWORK, 0), c.state.value)
    }

    @Test fun `an engine error is shown`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.ERROR); runCurrent()
        assertEquals(Registration.Failed(FailReason.ENGINE, 0), c.state.value)
    }

    @Test fun `switching off unregisters and shows off`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.OK); runCurrent()
        c.apply(on.copy(registerEnabled = false))
        assertEquals(Registration.Off, c.state.value)
        assertEquals(1, engine.unregisters)
        engine.send(EventKind.CLEARED); runCurrent()
        engine.send(EventKind.FAILED, 0); runCurrent()  // a late event changes nothing
        assertEquals(Registration.Off, c.state.value)
    }

    @Test fun `off when already off does nothing`() = runTest {
        val (engine, c) = setup()
        c.apply(on.copy(registerEnabled = false))
        assertEquals(0, engine.unregisters)
    }

    @Test fun `same settings do not register again, changed ones do`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        c.apply(on.copy(peerListUser = "x", registerAtStart = false))  // not part of the account
        assertEquals(1, engine.registers)
        c.apply(on.copy(port = "5060"))
        assertEquals(2, engine.registers)
    }

    @Test fun `a changed password after a refusal tries again`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        engine.send(EventKind.FAILED, 401); runCurrent()
        c.apply(on.copy(password = "other"))
        assertEquals(Registration.Registering, c.state.value)
        assertEquals(2, engine.registers)
    }

    @Test fun `switching off and on again registers again`() = runTest {
        val (engine, c) = setup()
        c.apply(on)
        c.apply(on.copy(registerEnabled = false))
        c.apply(on)
        assertEquals(2, engine.registers)
    }

    @Test fun `answers map to reasons`() {
        assertEquals(FailReason.BAD_CREDENTIALS, failureReason(401, true))
        assertEquals(FailReason.BAD_CREDENTIALS, failureReason(403, true))
        assertEquals(FailReason.UNREACHABLE, failureReason(0, true))
        assertEquals(FailReason.UNREACHABLE, failureReason(408, true))
        assertEquals(FailReason.SERVER_BUSY, failureReason(503, true))
        assertEquals(FailReason.OTHER, failureReason(404, true))
        assertEquals(FailReason.NO_NETWORK, failureReason(401, false))
    }

    @Test fun `labels`() {
        assertEquals("Not registered", Registration.Off.label())
        assertEquals("Registering...", Registration.Registering.label())
        assertEquals("Registered to x", Registration.Registered("x").label())
        assertEquals("Wrong user or password", Registration.Failed(FailReason.BAD_CREDENTIALS, 401).label())
        assertEquals("Failed (code 404)", Registration.Failed(FailReason.OTHER, 404).label())
    }
}
