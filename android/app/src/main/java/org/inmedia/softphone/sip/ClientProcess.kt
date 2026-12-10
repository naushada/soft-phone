package org.inmedia.softphone.sip

import java.io.InputStream
import java.io.OutputStream

/** A running `sip-client`: its stdout (events) and stdin (commands). */
interface ClientProcess {
    val events: InputStream
    val commands: OutputStream
    fun destroy()
}

/** Starts the client with this Lua config text. Throws [ClientMissing] if it is not installed. */
fun interface ClientLauncher {
    fun start(configLua: String): ClientProcess
}

class ClientMissing(message: String) : Exception(message)
