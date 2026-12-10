import SwiftUI

/// The main screen for now: the status, which opens the settings when tapped.
struct MainView: View {
    @ObservedObject var controller: RegistrationController
    let settings: SettingsModel
    @ObservedObject var peers: PeerListModel
    @ObservedObject var call: CallController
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
                if case .registered = controller.state {
                    PeerListView(model: peers, call: call, settings: { settings.settings })
                } else {
                    Spacer()
                }
            }
            .padding()
            .fullScreenCover(isPresented: Binding(get: { call.state.ringingIn }, set: { _ in })) {
                IncomingCallView(call: call)
            }
            .onAppear {
                #if DEBUG
                if DemoMode.scene == "settings" { showSettings = true }
                #endif
            }
            .navigationTitle("Soft Phone")
            .navigationDestination(isPresented: $showSettings) {
                SettingsView(model: settings).onDisappear { settings.save() }
            }
        }
    }
}
