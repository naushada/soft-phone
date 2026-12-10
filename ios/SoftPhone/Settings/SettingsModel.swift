import Foundation

/// Holds the settings being edited. Nothing here touches the network.
@MainActor
final class SettingsModel: ObservableObject {
    private let store: SettingsStore
    /// Told the account to use whenever the switch changes or the settings are saved.
    private let onApply: (AccountSettings) -> Void

    @Published private(set) var settings: AccountSettings
    @Published private(set) var problems: [Field: String]
    @Published private(set) var touched: Set<Field> = []

    init(store: SettingsStore, onApply: @escaping (AccountSettings) -> Void = { _ in }) {
        self.store = store
        self.onApply = onApply
        var loaded = store.load()
        // without "register at app start" the switch begins off
        if !loaded.registerAtStart { loaded.registerEnabled = false }
        settings = loaded
        problems = Validator.validate(loaded)
    }

    var canRegister: Bool { problems.isEmpty }

    func edit(_ field: Field?, _ change: (inout AccountSettings) -> Void) {
        var next = settings
        change(&next)
        // an invalid account cannot stay switched on
        if !Validator.validate(next).isEmpty { next.registerEnabled = false }
        settings = next
        problems = Validator.validate(next)
        if let field { touched.insert(field) }
    }

    /// The switch only turns on when every field is valid; all errors then show.
    func setRegisterEnabled(_ on: Bool) {
        if on && !canRegister {
            touched = Set(Field.allCases)
            return
        }
        settings.registerEnabled = on
        onApply(settings)
    }

    /// The OK button: with every field valid, saves, switches registration on and says true (the
    /// screen closes). Otherwise every error shows and nothing changes.
    @discardableResult
    func confirm() -> Bool {
        guard canRegister else {
            touched = Set(Field.allCases)
            return false
        }
        settings.registerEnabled = true
        save()
        return true
    }

    func shownProblem(_ field: Field) -> String? { touched.contains(field) ? problems[field] : nil }

    /// Called when the user leaves the screen.
    func save() {
        store.save(settings)
        onApply(settings)
    }
}
