import SwiftUI

/// Above the list while a call is in progress: who, what state, and Disconnect.
struct CallPanel: View {
    @ObservedObject var call: CallController

    var body: some View {
        if let peer = call.state.peer {
            VStack(alignment: .leading, spacing: 8) {
                Text(peer.name).font(.headline)
                status
                if case .failed = call.state {
                    Button("Dismiss") { call.dismiss() }.buttonStyle(.bordered)
                } else {
                    Button(role: .destructive) { call.disconnect() } label: {
                        Text("Disconnect").frame(maxWidth: .infinity)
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
