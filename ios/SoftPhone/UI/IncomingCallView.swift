import SwiftUI

/// Full screen while someone is calling: who, Answer, Decline.
struct IncomingCallView: View {
    @ObservedObject var call: CallController

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "phone.fill").font(.system(size: 44)).foregroundStyle(.secondary)
            Text("Incoming call").font(.title3).foregroundStyle(.secondary)
            // text only: a caller can put anything in its name
            Text(call.state.peer?.name ?? "").font(.largeTitle).multilineTextAlignment(.center).lineLimit(3)
            Text(call.state.peer?.user ?? "").font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            Spacer()
            HStack(spacing: 24) {
                Button(role: .destructive) { call.decline() } label: { Text("Decline").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).tint(.red)
                Button { call.answer() } label: { Text("Answer").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).tint(.green)
                    .disabled({ if case .answering = call.state { return true } else { return false } }())
            }
            .controlSize(.large)
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .padding()
    }
}
