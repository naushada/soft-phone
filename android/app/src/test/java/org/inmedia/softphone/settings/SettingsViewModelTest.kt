package org.inmedia.softphone.settings

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SettingsViewModelTest {
    private class Memory(var kept: AccountSettings = AccountSettings()) : SettingsStore {
        override fun load() = kept
        override fun save(settings: AccountSettings) { kept = settings }
    }

    private fun filled(vm: SettingsViewModel) {
        vm.edit(Field.USERNAME) { it.copy(username = "alice") }
        vm.edit(Field.PASSWORD) { it.copy(password = "secret") }
    }

    @Test fun `switch stays off while a field is invalid and shows every problem`() {
        val vm = SettingsViewModel(Memory())
        vm.setRegisterEnabled(true)
        assertFalse(vm.settings.registerEnabled)
        assertEquals("1 to 64 plain characters", vm.shownProblem(Field.PASSWORD))
    }

    @Test fun `problems show only for fields the user touched`() {
        val vm = SettingsViewModel(Memory())
        assertNull(vm.shownProblem(Field.USERNAME))
        vm.edit(Field.USERNAME) { it.copy(username = "Bad") }
        assertTrue(vm.shownProblem(Field.USERNAME) != null)
    }

    @Test fun `switch turns on when valid and off again when a field breaks`() {
        val vm = SettingsViewModel(Memory())
        filled(vm)
        vm.setRegisterEnabled(true)
        assertTrue(vm.settings.registerEnabled)
        vm.edit(Field.PORT) { it.copy(port = "0") }
        assertFalse(vm.settings.registerEnabled)
    }

    @Test fun `save and load round trip`() {
        val store = Memory()
        val vm = SettingsViewModel(store)
        filled(vm)
        vm.setRegisterEnabled(true)
        vm.save()
        assertEquals(vm.settings, SettingsViewModel(store).settings)
    }

    @Test fun `switch and save tell the app which account to use`() {
        val applied = mutableListOf<AccountSettings>()
        val vm = SettingsViewModel(Memory(), onApply = { applied += it })
        filled(vm)
        vm.setRegisterEnabled(true)
        assertTrue(applied.last().registerEnabled)
        vm.setRegisterEnabled(false)
        assertFalse(applied.last().registerEnabled)
        vm.save()
        assertEquals(3, applied.size)
    }

    @Test fun `invalid switch attempt applies nothing`() {
        val applied = mutableListOf<AccountSettings>()
        SettingsViewModel(Memory(), onApply = { applied += it }).setRegisterEnabled(true)
        assertTrue(applied.isEmpty())
    }

    @Test fun `without register at start the switch begins off`() {
        val store = Memory(AccountSettings(username = "alice", password = "p", registerEnabled = true, registerAtStart = false))
        assertFalse(SettingsViewModel(store).settings.registerEnabled)
        store.kept = store.kept.copy(registerAtStart = true)
        assertTrue(SettingsViewModel(store).settings.registerEnabled)
    }
}
