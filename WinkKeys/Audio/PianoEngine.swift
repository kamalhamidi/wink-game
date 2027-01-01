import AVFoundation

@MainActor
protocol SoundPlaying: AnyObject {
    func prepare(notes: Set<Int>) async
    func play(note midi: Int)
    /// Plays a metronome tick at a CACurrentMediaTime() moment, or immediately when nil.
    func tick(at time: TimeInterval?)
}

/// A small synthesized piano. Every sound is rendered before the round starts.
@MainActor
final class PianoEngine: SoundPlaying {
    private static let voiceCount = 8

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: Synth.sampleRate, channels: 1)
    private let voices = (0..<voiceCount).map { _ in AVAudioPlayerNode() }
    private let ticker = AVAudioPlayerNode()
    private var nextVoice = 0
    private var notes: [Int: AVAudioPCMBuffer] = [:]
    private var tickBuffer: AVAudioPCMBuffer?

    init() {
        for node in voices + [ticker] {
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
        }
    }

    func prepare(notes wanted: Set<Int>) async {
        let missing = wanted.subtracting(notes.keys)
        let needsTick = tickBuffer == nil
        let rendered = await Task.detached(priority: .userInitiated) {
            (notes: missing.map { ($0, Synth.note(midi: $0)) }, tick: needsTick ? Synth.tick() : [])
        }.value
        for (midi, wave) in rendered.notes { notes[midi] = buffer(from: wave) }
        if needsTick { tickBuffer = buffer(from: rendered.tick) }
        // Playback works with the silent switch on.
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        _ = ensureRunning()
    }

    func play(note midi: Int) {
        guard let buffer = notes[midi], ensureRunning() else { return }
        voices[nextVoice].scheduleBuffer(buffer, at: nil, options: .interrupts)
        nextVoice = (nextVoice + 1) % voices.count
    }

    func tick(at time: TimeInterval?) {
        guard let tickBuffer, ensureRunning() else { return }
        let when = time.map { AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: $0)) }
        ticker.scheduleBuffer(tickBuffer, at: when)
    }

    /// The system stops the engine on calls and route changes, so check before every sound.
    private func ensureRunning() -> Bool {
        if !engine.isRunning {
            engine.prepare()
            do { try engine.start() } catch { return false }
        }
        for node in voices + [ticker] where !node.isPlaying { node.play() }
        return true
    }

    private func buffer(from wave: [Float]) -> AVAudioPCMBuffer? {
        guard let format, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(wave.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        for (index, value) in wave.enumerated() { channel[index] = value }
        buffer.frameLength = AVAudioFrameCount(wave.count)
        return buffer
    }
}

enum Synth {
    static let sampleRate = 44_100.0
    private static let attack = 0.004
    private static let decay = 1.7              // seconds until a note has faded by 60 dB
    private static let harmonics = [1.0, 0.45, 0.22, 0.12, 0.06]
    private static let octaveLevel = 0.25
    private static let volume = 0.22

    static func frequency(midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    /// The note plus a quiet octave below.
    static func note(midi: Int) -> [Float] {
        let count = Int(decay * sampleRate)
        let attackFrames = attack * sampleRate
        return [Float](unsafeUninitializedCapacity: count) { wave, filled in
            wave.initialize(repeating: 0)
            for (base, level) in [(frequency(midi: midi), 1.0), (frequency(midi: midi - 12), octaveLevel)] {
                for (index, harmonic) in harmonics.enumerated() {
                    // A fading sine wave, made by turning and shrinking a point on a circle.
                    // Higher harmonics fade faster, as on a real string.
                    let angle = 2 * Double.pi * base * Double(index + 1) / sampleRate
                    let fade = exp(-log(1000.0) / (decay * sampleRate) * (1 + 0.5 * Double(index)))
                    let turnX = cos(angle) * fade, turnY = sin(angle) * fade
                    var x = harmonic * level * volume, y = 0.0
                    var frame = 0
                    while frame < count {
                        wave[frame] += Float(y)
                        (x, y) = (x * turnX - y * turnY, x * turnY + y * turnX)
                        frame += 1
                    }
                }
            }
            for frame in 0..<Int(attackFrames) { wave[frame] *= Float(Double(frame) / attackFrames) }
            filled = count
        }
    }

    static func tick() -> [Float] {
        (0..<Int(0.04 * sampleRate)).map { frame in
            let t = Double(frame) / sampleRate
            return Float(sin(2 * .pi * 1_500 * t) * exp(-t * 160) * 0.10 * min(1, t / 0.001))
        }
    }
}
