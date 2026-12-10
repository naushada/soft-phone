package org.inmedia.softphone.sip

import android.content.Context
import android.util.Log
import java.io.File
import java.io.InputStream
import java.io.OutputStream

/**
 * Starts the client from the app's native library folder. The build ships the `sip-client`
 * program as `libsip_client.so` so that Android unpacks it there, where it may be executed.
 */
class AndroidClientLauncher(private val context: Context) : ClientLauncher {
    override fun start(configLua: String): ClientProcess {
        val binary = File(context.applicationInfo.nativeLibraryDir, "libsip_client.so")
        if (!binary.canExecute()) throw ClientMissing("the phone engine is not installed")
        val config = File(context.noBackupFilesDir, "sip.lua")
        config.writeText(configLua)
        val process = ProcessBuilder(binary.path, "-c", config.path, "-a", "control").start()
        // the client logs to stderr; nothing may block on it, and nothing is kept
        Thread({
            process.errorStream.bufferedReader().forEachLine { Log.d("sip-client", it) }
        }, "sip-client-log").apply { isDaemon = true }.start()
        return object : ClientProcess {
            override val events: InputStream get() = process.inputStream
            override val commands: OutputStream get() = process.outputStream
            override fun destroy() = process.destroy()
        }
    }
}
