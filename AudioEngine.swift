import AVFoundation
import Foundation

final class TrackNodes {
    let mixer = AVAudioMixerNode()
    var voices: [AVAudioPlayerNode] = []
    var next = 0
}

enum Bus {
    static let preview = UUID()
    static let metronome = UUID()
}

final class AudioEngine: ObservableObject {
    @Published var isPlaying = false
    @Published var isRecording = false
    @Published var masterLevel: Float = 0
    @Published var seekTick = 0
    @Published var masterVolume: Float = 0.9 {
        didSet { engine.mainMixerNode.outputVolume = masterVolume }
    }

    /// Lido pela fila do sequenciador; escrito pela interface.
    var metronome = false

    private let engine = AVAudioEngine()
    private let queue = DispatchQueue(label: "batida.sequencer", qos: .userInteractive)
    private var timer: DispatchSourceTimer?
    private let clockLock = NSLock()

    // Relógio (protegido por clockLock)
    private var playing = false
    private var startSeconds = 0.0
    private var startPos = 0.0
    private var pausedPos = 0.0
    private var stepDur = 60.0 / 125.0 / 4.0
    private var nextStep = 0

    // Estado usado apenas na fila do sequenciador
    private var tracks: [Track] = []
    private var bpm = 125.0
    private var stepsPerBar = 16
    private var songBars = 4
    private var nodes: [UUID: TrackNodes] = [:]
    private var kit: [AVAudioPCMBuffer?] = Synth.defaultKit()
    private var synthCache: [String: AVAudioPCMBuffer] = [:]
    private let clickNormal = Synth.click(accent: false)
    private let clickAccent = Synth.click(accent: true)

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setPreferredIOBufferDuration(0.005)
        try? session.setActive(true)

        engine.mainMixerNode.outputVolume = masterVolume
        installMeter()

        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil
        ) { [weak self] _ in
            self?.queue.async { self?.ensureRunning() }
        }
        queue.async { self.ensureRunning() }
    }

    private func ensureRunning() {
        if engine.isRunning { return }
        engine.prepare()
        do { try engine.start() } catch { print("Falha ao iniciar o áudio: \(error)") }
    }

    private func installMeter() {
        let mixer = engine.mainMixerNode
        mixer.installTap(onBus: 0, bufferSize: 1024, format: mixer.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            guard let data = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            var peak: Float = 0
            for c in 0..<Int(buffer.format.channelCount) {
                for i in 0..<frames {
                    peak = max(peak, abs(data[c][i]))
                }
            }
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.masterLevel = max(peak, self.masterLevel * 0.86)
            }
        }
    }

    // MARK: Sincronização com o projeto

    func sync(tracks: [Track], bpm: Double, stepsPerBar: Int, songBars: Int) {
        queue.async {
            self.tracks = tracks
            self.stepsPerBar = stepsPerBar
            self.songBars = songBars
            let anySolo = tracks.contains { $0.solo }
            for t in tracks {
                let n = self.ensureNodes(t.id)
                let audible = !t.muted && (!anySolo || t.solo)
                n.mixer.outputVolume = audible ? Float(t.volume) : 0
            }
            if bpm != self.bpm {
                self.bpm = bpm
                self.synthCache.removeAll()
                self.reanchor(newStepDur: 60.0 / bpm / 4.0)
            }
        }
    }

    private func reanchor(newStepDur: Double) {
        clockLock.lock()
        if playing {
            let now = Self.nowSeconds()
            startPos = startPos + (now - startSeconds) / stepDur
            startSeconds = now
        }
        stepDur = newStepDur
        clockLock.unlock()
    }

    @discardableResult
    private func ensureNodes(_ id: UUID) -> TrackNodes {
        if let n = nodes[id] { return n }
        let n = TrackNodes()
        engine.attach(n.mixer)
        engine.connect(n.mixer, to: engine.mainMixerNode, format: Synth.format)
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: n.mixer, format: Synth.format)
            n.voices.append(p)
        }
        nodes[id] = n
        return n
    }

    static func nowSeconds() -> Double {
        AVAudioTime.seconds(forHostTime: mach_absolute_time())
    }

    // MARK: Transporte

    func play() {
        queue.async {
            self.ensureRunning()
            let now = Self.nowSeconds()
            self.clockLock.lock()
            let pos = self.pausedPos
            self.startPos = pos
            self.startSeconds = now + 0.08
            self.nextStep = Int(ceil(pos))
            self.playing = true
            self.clockLock.unlock()
            self.startTimer()
            DispatchQueue.main.async { self.isPlaying = true }
        }
    }

    func pause() {
        queue.async {
            let pos = self.currentStep()
            self.halt()
            self.clockLock.lock()
            self.pausedPos = pos
            self.clockLock.unlock()
            DispatchQueue.main.async { self.isPlaying = false; self.seekTick += 1 }
        }
    }

    func stop() {
        queue.async {
            self.halt()
            self.clockLock.lock()
            self.pausedPos = 0
            self.clockLock.unlock()
            DispatchQueue.main.async { self.isPlaying = false; self.seekTick += 1 }
        }
    }

    private func halt() {
        timer?.cancel()
        timer = nil
        clockLock.lock()
        playing = false
        clockLock.unlock()
        for n in nodes.values {
            for v in n.voices { v.stop() }
        }
    }

    func seek(toStep step: Double) {
        let target = max(0, step)
        queue.async {
            self.clockLock.lock()
            if self.playing {
                self.startPos = target
                self.startSeconds = Self.nowSeconds()
                self.nextStep = Int(ceil(target))
            } else {
                self.pausedPos = target
            }
            self.clockLock.unlock()
            for n in self.nodes.values {
                for v in n.voices { v.stop() }
            }
            DispatchQueue.main.async { self.seekTick += 1 }
        }
    }

    func toggleRecord() {
        isRecording.toggle()
    }

    /// Posição atual, em 16avos (sem voltar ao início quando a música repete).
    func currentStep() -> Double {
        clockLock.lock()
        defer { clockLock.unlock() }
        guard playing else { return pausedPos }
        return startPos + (Self.nowSeconds() - startSeconds) / stepDur
    }

    // MARK: Agendamento

    private func startTimer() {
        timer?.cancel()
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now(), repeating: .milliseconds(10), leeway: .milliseconds(1))
        t.setEventHandler { [weak self] in self?.tick() }
        t.resume()
        timer = t
    }

    private func tick() {
        let horizon = Self.nowSeconds() + 0.15
        let loop = max(1, songBars * stepsPerBar)
        while true {
            clockLock.lock()
            let n = nextStep
            let t = startSeconds + (Double(n) - startPos) * stepDur
            clockLock.unlock()
            if t > horizon { break }
            scheduleStep(n % loop, at: t)
            clockLock.lock()
            nextStep += 1
            clockLock.unlock()
        }
    }

    private func scheduleStep(_ step: Int, at t: Double) {
        for track in tracks {
            for clip in track.clips {
                let local = step - clip.startBar * stepsPerBar
                if local < 0 || local >= clip.bars * stepsPerBar { continue }
                for note in clip.notes where note.step == local {
                    if let buf = buffer(for: track.kind, note: note) {
                        play(buf, on: track.id, at: t)
                    }
                }
            }
        }
        if metronome && step % 4 == 0 {
            let accent = step % stepsPerBar == 0
            play(accent ? clickAccent : clickNormal, on: Bus.metronome, at: t)
        }
    }

    private func buffer(for kind: TrackKind, note: Note) -> AVAudioPCMBuffer? {
        if kind == .drums {
            let i = note.pitch
            if i >= 0 && i < kit.count { return kit[i] }
            return nil
        }
        let secs = Double(note.length) * stepDur
        let key = "\(kind.rawValue)-\(note.pitch)-\(Int(secs * 1000))"
        if let cached = synthCache[key] { return cached }
        let b: AVAudioPCMBuffer
        switch kind {
        case .piano: b = Synth.piano(pitch: note.pitch, length: secs)
        case .bass:  b = Synth.bass808(pitch: note.pitch, length: secs)
        default:     b = Synth.riser(length: secs)
        }
        synthCache[key] = b
        return b
    }

    private func play(_ buffer: AVAudioPCMBuffer, on id: UUID, at t: Double) {
        ensureRunning()
        guard engine.isRunning else { return }
        let n = ensureNodes(id)
        let voice = n.voices[n.next]
        n.next = (n.next + 1) % n.voices.count
        voice.stop()
        voice.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        let when = AVAudioTime(hostTime: AVAudioTime.hostTime(forSeconds: max(t, Self.nowSeconds())))
        voice.play(at: when)
    }

    // MARK: Pré-escuta

    func preview(kind: TrackKind, pitch: Int) {
        queue.async {
            let note = Note(step: 0, length: 2, pitch: pitch)
            if let buf = self.buffer(for: kind, note: note) {
                self.play(buf, on: Bus.preview, at: 0)
            }
        }
    }

    // MARK: Kits de bateria

    func loadKit(_ urls: [URL]) {
        DispatchQueue.global(qos: .userInitiated).async {
            var buffers: [AVAudioPCMBuffer?] = []
            for i in 0..<16 {
                buffers.append(i < urls.count ? Self.loadBuffer(url: urls[i]) : nil)
            }
            self.queue.async { self.kit = buffers }
        }
    }

    func useDefaultKit() {
        queue.async { self.kit = Synth.defaultKit() }
    }

    static func loadBuffer(url: URL) -> AVAudioPCMBuffer? {
        let target = Synth.format
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let inFormat = file.processingFormat
        let frameCount = AVAudioFrameCount(file.length)
        guard frameCount > 0,
              let inBuf = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: frameCount) else { return nil }
        do { try file.read(into: inBuf) } catch { return nil }
        if inFormat == target { return inBuf }

        guard let converter = AVAudioConverter(from: inFormat, to: target) else { return nil }
        let ratio = target.sampleRate / inFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(frameCount) * ratio) + 1024
        guard let outBuf = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }

        var consumed = false
        var error: NSError?
        let status = converter.convert(to: outBuf, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return inBuf
        }
        if status == .error || error != nil { return nil }
        return outBuf
    }
}
