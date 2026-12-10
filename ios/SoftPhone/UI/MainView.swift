import SwiftUI

/// The main screen for now: the status, which opens the settings when tapped.
struct MainView: View {
    @ObservedObject var controller: RegistrationController
    let settings: SettingsModel
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 24) {
                Button { showSettings = true } label: {
                    HStack(spacing: 12) {
                        StatusIcon(state: controller.state)
                        Text(controller.state.label)
                        Spacer()
                        Text("Settings").foregroundStyle(.tint)
                    }
                    .padding(8)
                }
                .buttonStyle(.plain)
                Text("The list of people to call comes next.")
                Spacer()
            }
            .padding()
            .navigationTitle("Soft Phone")
            .navigationDestination(isPresented: $showSettings) {
                SettingsView(model: settings).onDisappear { settings.save() }
            }
        }
    }
}
