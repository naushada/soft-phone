import AVFoundation

/// The microphone permission and the `playAndRecord` / `voiceChat` audio session (SPEC.md section 6).
struct SystemCallAudio: CallAudio {
    private let ringback = RingbackPlayer()

    func setRingback(_ on: Bool) { on ? ringback.start() : ringback.stop() }

    func begin() async -> Bool {
        let granted: Bool = await withCheckedContinuation { continuation in
            if #available(iOS 17, *) {
                AVAudioApplication.requestRecordPermission { continuation.resume(returning: $0) }
            } else {
                AVAudioSession.sharedInstance().requestRecordPermission { continuation.resume(returning: $0) }
            }
        }
        guard granted else { return false }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth])
            try session.setActive(true)
        } catch {
            return false
        }
        // iOS keeps its own microphone mute across apps; a call starts with the microphone live
        if #available(iOS 17, *) { try? AVAudioApplication.shared.setInputMuted(false) }
        return true
    }

    var canMute: Bool {
        if #available(iOS 17, *) { return true } else { return false }
    }

    func setMuted(_ muted: Bool) {
        if #available(iOS 17, *) { try? AVAudioApplication.shared.setInputMuted(muted) }
    }

    func setSpeaker(_ on: Bool) {
        try? AVAudioSession.sharedInstance().overrideOutputAudioPort(on ? .speaker : .none)
    }

    func end() {
        ringback.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
