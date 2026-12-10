import SwiftUI

@main
struct SoftPhoneApp: App {
    @StateObject private var app = AppModel()

    var body: some Scene {
        WindowGroup { MainView(controller: app.controller, settings: app.settings, peers: app.peers, call: app.call) }
    }
}
