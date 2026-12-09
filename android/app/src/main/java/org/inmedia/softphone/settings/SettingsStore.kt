package org.inmedia.softphone.settings

/** Where the settings are kept between runs. */
interface SettingsStore {
    fun load(): AccountSettings
    fun save(settings: AccountSettings)
}
