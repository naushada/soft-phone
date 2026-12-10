package org.inmedia.softphone.sip

import java.io.IOException
import org.inmedia.softphone.settings.AccountSettings

/**
 * Runs the C++ `sip-client` in control mode and talks to it over its stdin and stdout.
 * One process per account: a new [register] stops the old one first.
 */
class PipeEngine(
    private val launcher: ClientLauncher,
    private val networkUp: () -> Boolean,
    private val accountFile: String,
    /** Removes the login the client saved: the password lives only in the Keystore. */
    private val forgetSavedLogin: () -> Unit = {},
) : SipEngine {
    override var listener: ((EngineEvent) -> Unit)? = null

    private class Run(val process: ClientProcess, val settings: AccountSettings) {
        @Volatile var stopping = false
    }

    private var current: Run? = null

    @Synchronized
    override fun register(settings: AccountSettings) {
        stopCurrent()
        forgetSavedLogin()
        val process = try {
            launcher.start(ClientConfig.lua(settings, accountFile))
        } catch (e: ClientMissing) {
            emit(EngineEvent(EventKind.ERROR, text = e.message ?: "client missing"))
            return
        } catch (e: IOException) {
            emit(EngineEvent(EventKind.ERROR, text = "cannot start the client"))
            return
        }
        val run = Run(process, settings)
        current = run
        Thread({ read(run) }, "sip-client-events").apply { isDaemon = true }.start()
    }

    @Synchronized
    override fun unregister() {
        stopCurrent()
    }

    private fun stopCurrent() {
        val run = current ?: return
        current = null
        run.stopping = true
        try {
            run.process.commands.write(ControlProtocol.QUIT.toByteArray())
            run.process.commands.flush()
        } catch (_: IOException) {
        }
        // the reader sees the client end and reports CLEARED; a client that does not quit is killed
        Thread({
            Thread.sleep(QUIT_WAIT_MS)
            run.process.destroy()
        }, "sip-client-reaper").apply { isDaemon = true }.start()
    }

    private fun read(run: Run) {
        var sentAccount = false
        try {
            run.process.events.bufferedReader(Charsets.UTF_8).forEachLine { line ->
                when (val parsed = ControlProtocol.parse(line)) {
                    ControlProtocol.Line.NeedAccount -> if (!sentAccount) {
                        sentAccount = true
                        send(run, ControlProtocol.account(run.settings.username, run.settings.password))
                    }
                    ControlProtocol.Line.Registered -> if (!run.stopping) emit(EngineEvent(EventKind.OK))
                    is ControlProtocol.Line.RegisterFailed -> if (!run.stopping) {
                        emit(EngineEvent(EventKind.FAILED, parsed.code, networkUp()))
                    }
                    is ControlProtocol.Line.Error -> if (!run.stopping) {
                        emit(EngineEvent(EventKind.ERROR, text = parsed.text))
                    }
                    ControlProtocol.Line.Other -> {}
                }
            }
        } catch (_: IOException) {
        }
        // end of file: the client has exited
        if (run.stopping) {
            emit(EngineEvent(EventKind.CLEARED))
        } else {
            emit(EngineEvent(EventKind.ERROR, text = "the client exited"))
        }
    }

    private fun send(run: Run, line: String) {
        try {
            run.process.commands.write(line.toByteArray(Charsets.UTF_8))
            run.process.commands.flush()
        } catch (_: IOException) {
        }
    }

    private fun emit(event: EngineEvent) {
        listener?.invoke(event)
    }

    companion object {
        const val QUIT_WAIT_MS = 3_000L
    }
}
