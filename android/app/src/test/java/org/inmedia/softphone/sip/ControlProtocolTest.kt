package org.inmedia.softphone.sip

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.inmedia.softphone.sip.ControlProtocol.Line

class ControlProtocolTest {
    @Test fun `registration lines`() {
        assertEquals(Line.Registered, ControlProtocol.parse("REGISTERED"))
        assertEquals(Line.RegisterFailed(401), ControlProtocol.parse("REGISTER_FAILED 401"))
        assertEquals(Line.RegisterFailed(0), ControlProtocol.parse("REGISTER_FAILED"))
        assertEquals(Line.RegisterFailed(0), ControlProtocol.parse("REGISTER_FAILED x"))
        assertEquals(Line.NeedAccount, ControlProtocol.parse("NEED_ACCOUNT"))
    }

    @Test fun `error text runs to the end of the line`() {
        assertEquals(Line.Error("no microphone, sorry"), ControlProtocol.parse("ERROR no microphone, sorry"))
    }

    @Test fun `call events and unknown lines are left alone`() {
        for (l in listOf("RINGING", "CONNECTED", "INCOMING sip:bob@x bob", "ENDED peer hung up",
                         "DEVICE a b c", "", "whatever", "REGISTEREDX")) {
            assertEquals(l, Line.Other, ControlProtocol.parse(l))
        }
    }

    @Test fun `commands end in a newline only`() {
        assertEquals("ACCOUNT alice a pass phrase\n", ControlProtocol.account("alice", "a pass phrase"))
        assertEquals("QUIT\n", ControlProtocol.QUIT)
        assertTrue('\r' !in ControlProtocol.account("alice", "x"))
    }
}
