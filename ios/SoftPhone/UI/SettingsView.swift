import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    @State private var advanced = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let s = model.settings
        Form {
            Section("Account") {
                Toggle("Register to server", isOn: Binding(get: { s.registerEnabled }, set: model.setRegisterEnabled))
                text("Server", s.server, .server, keyboard: .URL) { $0.server = $1.trimmingCharacters(in: .whitespaces) }
                text("Username", s.username, .username) { $0.username = $1.trimmingCharacters(in: .whitespaces) }
                secret("Password", s.password, .password) { $0.password = $1 }
                text("Display name", s.displayName, .displayName) { $0.displayName = $1 }
            }
            Section {
                Button { if model.confirm() { dismiss() } } label: {
                    Text("OK").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                if !model.touched.isEmpty && !model.canRegister {
                    Text("Fix the fields marked in red.").font(.footnote).foregroundStyle(.red)
                }
            }
            Button(advanced ? "Hide advanced" : "Advanced") { advanced.toggle() }
            if advanced {
                Section("Advanced") {
                    text("Port", s.port, .port, keyboard: .numberPad) { $0.port = $1.trimmingCharacters(in: .whitespaces) }
                    Picker("Transport", selection: Binding(get: { s.transport }, set: { t in model.edit(nil) { $0.transport = t } })) {
                        ForEach(Transport.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    text("Auth username (if different)", s.authUsername, .authUsername) { $0.authUsername = $1.trimmingCharacters(in: .whitespaces) }
                    text("Registration expiry (s)", s.expirySeconds, .expiry, keyboard: .numberPad) { $0.expirySeconds = $1.trimmingCharacters(in: .whitespaces) }
                    text("Peer list URL", s.peerListUrl, .peerListUrl, keyboard: .URL) { $0.peerListUrl = $1.trimmingCharacters(in: .whitespaces) }
                    text("Peer list user (only if different)", s.peerListUser, nil) { $0.peerListUser = $1.trimmingCharacters(in: .whitespaces) }
                    secret("Peer list password (only if different)", s.peerListPassword, nil) { $0.peerListPassword = $1 }
                    Toggle("Register at app start", isOn: Binding(get: { s.registerAtStart }, set: { on in model.edit(nil) { $0.registerAtStart = on } }))
                }
            }
        }
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
            }
        }
    }

    private func text(_ label: String, _ value: String, _ field: Field?, keyboard: UIKeyboardType = .default,
                      change: @escaping (inout AccountSettings, String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            TextField(label, text: Binding(get: { value }, set: { t in model.edit(field) { change(&$0, t) } }))
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            problem(field)
        }
    }

    private func secret(_ label: String, _ value: String, _ field: Field?,
                        change: @escaping (inout AccountSettings, String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            SecretField(label: label, value: value) { t in model.edit(field) { change(&$0, t) } }
            problem(field)
        }
    }

    @ViewBuilder private func problem(_ field: Field?) -> some View {
        if let field, let text = model.shownProblem(field) {
            Text(text).font(.footnote).foregroundStyle(.red)
        }
    }
}

/// A password: dots, or the text itself after Show. A plain text field is the fallback when the
/// secure one will not take the keyboard.
struct SecretField: View {
    let label: String
    let value: String
    let onChange: (String) -> Void
    @State private var shown = false

    var body: some View {
        HStack {
            Group {
                if shown {
                    TextField(label, text: binding).keyboardType(.asciiCapable)
                } else {
                    SecureField(label, text: binding)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            Button(shown ? "Hide" : "Show") { shown.toggle() }
                .buttonStyle(.borderless)
        }
    }

    private var binding: Binding<String> { Binding(get: { value }, set: onChange) }
}
