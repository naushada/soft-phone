package org.inmedia.softphone.settings

import android.content.Context

/** Plain fields in SharedPreferences; the two passwords only sealed by [SecretBox]. */
class PreferencesStore(context: Context, private val box: SecretBox = SecretBox()) : SettingsStore {
    private val prefs = context.getSharedPreferences("account", Context.MODE_PRIVATE)

    override fun load(): AccountSettings {
        val d = AccountSettings()
        return AccountSettings(
            server = prefs.getString("server", d.server)!!,
            username = prefs.getString("username", d.username)!!,
            password = box.open(prefs.getString("password", "")!!),
            displayName = prefs.getString("displayName", d.displayName)!!,
            port = prefs.getString("port", d.port)!!,
            transport = runCatching { Transport.valueOf(prefs.getString("transport", "")!!) }
                .getOrDefault(d.transport),
            authUsername = prefs.getString("authUsername", d.authUsername)!!,
            expirySeconds = prefs.getString("expiry", d.expirySeconds)!!,
            peerListUrl = prefs.getString("peerListUrl", d.peerListUrl)!!,
            peerListUser = prefs.getString("peerListUser", d.peerListUser)!!,
            peerListPassword = box.open(prefs.getString("peerListPassword", "")!!),
            registerAtStart = prefs.getBoolean("registerAtStart", d.registerAtStart),
            registerEnabled = prefs.getBoolean("registerEnabled", d.registerEnabled),
        )
    }

    override fun save(settings: AccountSettings) {
        prefs.edit()
            .putString("server", settings.server)
            .putString("username", settings.username)
            .putString("password", box.seal(settings.password))
            .putString("displayName", settings.displayName)
            .putString("port", settings.port)
            .putString("transport", settings.transport.name)
            .putString("authUsername", settings.authUsername)
            .putString("expiry", settings.expirySeconds)
            .putString("peerListUrl", settings.peerListUrl)
            .putString("peerListUser", settings.peerListUser)
            .putString("peerListPassword", box.seal(settings.peerListPassword))
            .putBoolean("registerAtStart", settings.registerAtStart)
            .putBoolean("registerEnabled", settings.registerEnabled)
            .apply()
    }
}
