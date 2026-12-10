import AVFoundation

/// The tone a caller hears while the other phone rings: 425 Hz, 1 s on and 4 s off (the
/// European ringback), made here because the client plays no sound before the answer.
enum Ringback {
    static let sampleRate = 8000
    static let frequency = 425.0
    static let onSeconds = 1
    static let offSeconds = 4

    /// One cycle as a 16-bit mono WAV file.
    static func wav() -> Data {
        let on = sampleRate * onSeconds
        let total = sampleRate * (onSeconds + offSeconds)
        var pcm = Data(capacity: total * 2)
        for i in 0..<total {
            var sample: Int16 = 0
            if i < on {
                // a short fade at both ends, so the tone does not click
                let fade = min(1.0, Double(min(i, on - 1 - i)) / 80.0)
                sample = Int16(8000.0 * fade * sin(2 * Double.pi * frequency * Double(i) / Double(sampleRate)))
            }
            withUnsafeBytes(of: sample.littleEndian) { pcm.append(contentsOf: $0) }
        }
        var data = Data("RIFF".utf8)
        func put32(_ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { data.append(contentsOf: $0) } }
        func put16(_ v: Int) { withUnsafeBytes(of: UInt16(v).littleEndian) { data.append(contentsOf: $0) } }
        put32(36 + pcm.count)
        data.append(Data("WAVEfmt ".utf8))
        put32(16); put16(1); put16(1); put32(sampleRate); put32(sampleRate * 2); put16(2); put16(16)
        data.append(Data("data".utf8))
        put32(pcm.count)
        data.append(pcm)
        return data
    }
}

/// Plays the ringback in a loop until stopped.
final class RingbackPlayer {
    private var player: AVAudioPlayer?

    func start() {
        guard player == nil, let p = try? AVAudioPlayer(data: Ringback.wav()) else { return }
        p.numberOfLoops = -1
        p.play()
        player = p
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
