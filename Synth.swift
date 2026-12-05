import AVFoundation

/// Gera os sons embutidos como buffers de áudio prontos para tocar.
enum Synth {
    static let sampleRate: Double = 44100
    static let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)!

    static func make(duration: Double, _ gen: (Double) -> Float) -> AVAudioPCMBuffer {
        let frames = max(1, Int(duration * sampleRate))
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buf.frameLength = AVAudioFrameCount(frames)
        let left = buf.floatChannelData![0]
        let right = buf.floatChannelData![1]
        for i in 0..<frames {
            let v = gen(Double(i) / sampleRate)
            left[i] = v
            right[i] = v
        }
        return buf
    }

    private static func tailFade(_ t: Double, _ duration: Double, _ release: Double) -> Double {
        let left = duration - t
        return left < release ? max(0, left / release) : 1
    }

    // MARK: Bateria

    static func kick() -> AVAudioPCMBuffer {
        var phase = 0.0
        return make(duration: 0.5) { t in
            let f = 48.0 + 130.0 * exp(-t * 28.0)
            phase += 2.0 * Double.pi * f / sampleRate
            let env = exp(-t * 7.5) * min(1.0, t * 800.0)
            return Float(sin(phase) * env * 0.95)
        }
    }

    static func snare() -> AVAudioPCMBuffer {
        make(duration: 0.3) { t in
            let n = Double.random(in: -1...1)
            let body = sin(2.0 * Double.pi * 190.0 * t) * exp(-t * 28.0)
            return Float((n * exp(-t * 20.0) * 0.6 + body * 0.5) * 0.9)
        }
    }

    static func clap() -> AVAudioPCMBuffer {
        make(duration: 0.35) { t in
            let n = Double.random(in: -1...1)
            var env = exp(-t * 14.0) * 0.5
            for off in [0.0, 0.011, 0.022] where t >= off {
                env = max(env, exp(-(t - off) * 70.0) * 0.9)
            }
            return Float(n * env * 0.8)
        }
    }

    static func hat(decay: Double, duration: Double) -> AVAudioPCMBuffer {
        var prev = 0.0
        return make(duration: duration) { t in
            let n = Double.random(in: -1...1)
            let highpassed = n - prev
            prev = n
            return Float(highpassed * exp(-t * decay) * 0.45)
        }
    }

    static func tom(base: Double) -> AVAudioPCMBuffer {
        var phase = 0.0
        return make(duration: 0.45) { t in
            let f = base + base * 0.8 * exp(-t * 18.0)
            phase += 2.0 * Double.pi * f / sampleRate
            return Float(sin(phase) * exp(-t * 9.0) * 0.85)
        }
    }

    static func rim() -> AVAudioPCMBuffer {
        make(duration: 0.12) { t in
            let click = sin(2.0 * Double.pi * 900.0 * t) * exp(-t * 90.0)
            let n = Double.random(in: -1...1) * exp(-t * 120.0) * 0.3
            return Float((click + n) * 0.7)
        }
    }

    static func defaultKit() -> [AVAudioPCMBuffer?] {
        var kit: [AVAudioPCMBuffer?] = [
            kick(), snare(), clap(),
            hat(decay: 70, duration: 0.12),
            hat(decay: 9, duration: 0.5),
            tom(base: 90), tom(base: 140), rim()
        ]
        while kit.count < 16 { kit.append(nil) }
        return kit
    }

    // MARK: Instrumentos

    static func piano(pitch: Int, length: Double) -> AVAudioPCMBuffer {
        let f = 440.0 * pow(2.0, Double(pitch - 69) / 12.0)
        let dur = length + 0.35
        let harmonics: [(Double, Double)] = [(1, 1.0), (2, 0.45), (3, 0.22), (4, 0.12), (5, 0.06)]
        return make(duration: dur) { t in
            var s = 0.0
            for (k, a) in harmonics where f * k < 12000 {
                s += a * sin(2.0 * Double.pi * f * k * t)
            }
            let attack = min(1.0, t / 0.004)
            let decay = exp(-t * (1.6 + f / 400.0))
            return Float(s * attack * decay * tailFade(t, dur, 0.12) * 0.22)
        }
    }

    static func bass808(pitch: Int, length: Double) -> AVAudioPCMBuffer {
        let f = 440.0 * pow(2.0, Double(pitch - 69) / 12.0)
        let dur = length + 0.4
        var phase = 0.0
        return make(duration: dur) { t in
            let fr = f * (1.0 + 1.2 * exp(-t * 30.0))
            phase += 2.0 * Double.pi * fr / sampleRate
            let s = tanh(sin(phase) * 1.8)
            let env = min(1.0, t / 0.003) * exp(-t * 1.2)
            return Float(s * env * tailFade(t, dur, 0.15) * 0.5)
        }
    }

    static func riser(length: Double) -> AVAudioPCMBuffer {
        var y = 0.0
        let dur = max(0.2, length)
        return make(duration: dur) { t in
            let p = t / dur
            let a = 0.02 + 0.5 * p * p
            y += a * (Double.random(in: -1...1) - y)
            return Float(y * (0.3 + 0.7 * p) * tailFade(t, dur, 0.08) * 1.6)
        }
    }

    // MARK: Metrônomo

    static func click(accent: Bool) -> AVAudioPCMBuffer {
        let f = accent ? 2000.0 : 1400.0
        return make(duration: 0.05) { t in
            Float(sin(2.0 * Double.pi * f * t) * exp(-t * 90.0) * 0.5)
        }
    }
}
