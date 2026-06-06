import AVFoundation

// Synthesises simple retro beeps — no audio files needed.
final class AudioManager {

    private let engine  = AVAudioEngine()
    private let player  = AVAudioPlayerNode()
    private let format: AVAudioFormat

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try? engine.start()
    }

    // MARK: Public

    func playWall()   { beep(freq: 480, duration: 0.04, shape: .square, volume: 0.35) }
    func playPaddle() { beep(freq: 320, duration: 0.06, shape: .square, volume: 0.45) }
    func playBrick()  { beep(freq: 660, duration: 0.05, shape: .square, volume: 0.40) }
    func playDead()   { beep(freq: 110, duration: 0.40, shape: .sine,   volume: 0.55) }

    // MARK: Private

    private enum Shape { case sine, square }

    private func beep(freq: Float, duration: Float, shape: Shape, volume: Float) {
        let sampleRate: Float = 44100
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buf.frameLength = frameCount

        let data = buf.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Float(i) / sampleRate
            let raw: Float
            switch shape {
            case .sine:
                raw = sin(2 * .pi * freq * t)
            case .square:
                raw = sin(2 * .pi * freq * t) >= 0 ? 1 : -1
            }
            // Simple linear fade-out to avoid clicks
            let env = 1 - (Float(i) / Float(frameCount))
            data[i] = raw * env * volume
        }

        DispatchQueue.global(qos: .userInteractive).async { [weak self] in
            self?.player.scheduleBuffer(buf, completionHandler: nil)
            if self?.player.isPlaying == false { self?.player.play() }
        }
    }
}
