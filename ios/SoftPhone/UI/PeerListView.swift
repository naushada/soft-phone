import SwiftUI

/// Who can be called. Shown when registered.
struct PeerListView: View {
    @ObservedObject var model: PeerListModel
    @ObservedObject var call: CallController
    let settings: () -> AccountSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let error = model.error {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
            if model.loaded && model.peers.isEmpty && model.error == nil {
                Text("Nobody else is registered").foregroundStyle(.secondary).padding(.top, 8)
            }
            CallPanel(call: call)
            List(model.peers) { peer in
                HStack {
                    VStack(alignment: .leading) {
                        Text(peer.name)
                        Text(peer.user).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Call") { call.call(peer) }
                        .buttonStyle(.borderedProminent)
                        .disabled(call.state.busy)
                }
                .opacity(model.error == nil ? 1 : 0.5)  // greyed: an older list
            }
            .listStyle(.plain)
            .refreshable { await model.refresh(settings()) }
        }
        .task { await model.run(settings) }  // cancelled when the view goes away
    }
}
