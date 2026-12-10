import SwiftUI

/// Above the list while a call is in progress: who, what state, and Disconnect.
struct CallPanel: View {
    @ObservedObject var call: CallController

    var body: some View {
        if let peer = call.state.peer {
            VStack(alignment: .leading, spacing: 8) {
                Text(peer.name).font(.headline)
                status
                if case .connected = call.state {
                    HStack(spacing: 12) {
                        if call.canMute {
                            toggle(call.muted ? "Unmute" : "Mute", on: call.muted,
                                   icon: call.muted ? "mic.slash.fill" : "mic.fill") { call.toggleMute() }
                        }
                        toggle("Speaker", on: call.speaker, icon: "speaker.wave.3.fill") { call.toggleSpeaker() }
                    }
                }
                if case .failed = call.state {
                    Button("Dismiss") { call.dismiss() }.buttonStyle(.bordered)
                } else {
                    Button(role: .destructive) { call.disconnect() } label: {
                        Text(disconnectTitle).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .disabled({ if case .ending = call.state { return true } else { return false } }())
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    /// "Cancel" until the other side has answered, "Disconnect" after.
    private var disconnectTitle: String {
        switch call.state {
        case .calling, .ringing, .answering: return "Cancel"
        default: return "Disconnect"
        }
    }

    private func toggle(_ title: String, on: Bool, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(on ? .blue : Color(.systemGray3))
        .foregroundStyle(on ? .white : .primary)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var status: some View {
        switch call.state {
        case .calling: Text("Calling...")
        case .ringing: Text("Ringing...")
        case .ending: Text("Ending...")
        case .incoming: Text("Incoming call")
        case .answering: Text("Answering...")
        case .connected(_, let since):
            TimelineView(.periodic(from: since, by: 1)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(since)))
                Text(String(format: "Connected  %d:%02d", seconds / 60, seconds % 60)).monospacedDigit()
            }
        case .failed(_, let reason): Text(reason).foregroundStyle(.red)
        case .idle: EmptyView()
        }
    }
}
