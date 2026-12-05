import SwiftUI

struct ProjectFile: Codable {
    var tracks: [Track]
    var bpm: Double
    var beatsPerBar: Int
}

final class ProjectStore: ObservableObject {
    @Published var tracks: [Track] = [] { didSet { syncEngine() } }
    @Published var bpm: Double = 125 { didSet { syncEngine() } }
    @Published var beatsPerBar: Int = 4 { didSet { syncEngine() } }
    @Published var selectedTrackID: UUID?
    @Published var selectedClipID: UUID?
    @Published private(set) var undoStack: [[Track]] = []
    @Published private(set) var redoStack: [[Track]] = []
    @Published var toast: String?
    @Published var metronome = false { didSet { engine?.metronome = metronome } }

    weak var engine: AudioEngine?

    var stepsPerBar: Int { beatsPerBar * 4 }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var songBars: Int {
        let ends = tracks.flatMap { $0.clips }.map { $0.startBar + $0.bars }
        return max(1, ends.max() ?? 1)
    }

    static var projectFolder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Projetos", isDirectory: true)
    }

    init() {
        tracks = Track.defaults()
        load()
    }

    func attach(_ engine: AudioEngine) {
        self.engine = engine
        engine.metronome = metronome
        syncEngine()
    }

    private func syncEngine() {
        engine?.sync(tracks: tracks, bpm: bpm, stepsPerBar: stepsPerBar, songBars: songBars)
    }

    // MARK: Desfazer / refazer

    func beginEdit() {
        undoStack.append(tracks)
        if undoStack.count > 60 { undoStack.removeFirst() }
        redoStack.removeAll()
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(tracks)
        tracks = previous
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(tracks)
        tracks = next
    }

    // MARK: Pistas

    private func index(of id: UUID) -> Int? {
        tracks.firstIndex(where: { $0.id == id })
    }

    func toggleMute(_ id: UUID) {
        guard let i = index(of: id) else { return }
        tracks[i].muted.toggle()
    }

    func toggleSolo(_ id: UUID) {
        guard let i = index(of: id) else { return }
        tracks[i].solo.toggle()
    }

    func setVolume(_ id: UUID, _ value: Double) {
        guard let i = index(of: id) else { return }
        tracks[i].volume = min(1, max(0, value))
    }

    // MARK: Clipes

    func selectClip(trackID: UUID, clipID: UUID) {
        selectedTrackID = trackID
        selectedClipID = clipID
    }

    func addClip(trackID: UUID, bar: Int) {
        guard bar >= 0, let ti = index(of: trackID) else { return }
        let overlaps = tracks[ti].clips.contains { bar >= $0.startBar && bar < $0.startBar + $0.bars }
        if overlaps { return }
        beginEdit()
        let clip = Clip(startBar: bar, bars: 1, notes: [])
        tracks[ti].clips.append(clip)
        selectClip(trackID: trackID, clipID: clip.id)
    }

    func moveClip(trackID: UUID, clipID: UUID, deltaBars: Int) {
        guard let ti = index(of: trackID),
              let ci = tracks[ti].clips.firstIndex(where: { $0.id == clipID }) else { return }
        let clip = tracks[ti].clips[ci]
        let newStart = max(0, clip.startBar + deltaBars)
        let overlaps = tracks[ti].clips.contains {
            $0.id != clipID && newStart < $0.startBar + $0.bars && $0.startBar < newStart + clip.bars
        }
        if overlaps || newStart == clip.startBar { return }
        beginEdit()
        tracks[ti].clips[ci].startBar = newStart
    }

    func resizeClip(trackID: UUID, clipID: UUID, delta: Int) {
        guard let ti = index(of: trackID),
              let ci = tracks[ti].clips.firstIndex(where: { $0.id == clipID }) else { return }
        let clip = tracks[ti].clips[ci]
        let newBars = min(16, max(1, clip.bars + delta))
        let overlaps = tracks[ti].clips.contains {
            $0.id != clipID && clip.startBar < $0.startBar + $0.bars && $0.startBar < clip.startBar + newBars
        }
        if overlaps || newBars == clip.bars { return }
        beginEdit()
        tracks[ti].clips[ci].bars = newBars
    }

    func duplicateClip(trackID: UUID, clipID: UUID) {
        guard let ti = index(of: trackID),
              let ci = tracks[ti].clips.firstIndex(where: { $0.id == clipID }) else { return }
        let clip = tracks[ti].clips[ci]
        let newStart = clip.startBar + clip.bars
        let overlaps = tracks[ti].clips.contains {
            newStart < $0.startBar + $0.bars && $0.startBar < newStart + clip.bars
        }
        if overlaps { return }
        beginEdit()
        var copy = clip
        copy.id = UUID()
        copy.startBar = newStart
        copy.notes = clip.notes.map { note in
            var n = note
            n.id = UUID()
            return n
        }
        tracks[ti].clips.append(copy)
        selectClip(trackID: trackID, clipID: copy.id)
    }

    func deleteClip(trackID: UUID, clipID: UUID) {
        guard let ti = index(of: trackID) else { return }
        beginEdit()
        tracks[ti].clips.removeAll(where: { $0.id == clipID })
        if selectedClipID == clipID { selectedClipID = nil }
    }

    func clearProject() {
        beginEdit()
        tracks = Track.blank()
        selectedClipID = nil
        showToast("Projeto em branco")
    }

    // MARK: Salvar e carregar

    private var fileURL: URL {
        Self.projectFolder.appendingPathComponent("Projeto.json")
    }

    func save() {
        let file = ProjectFile(tracks: tracks, bpm: bpm, beatsPerBar: beatsPerBar)
        do {
            let data = try JSONEncoder().encode(file)
            try FileManager.default.createDirectory(at: Self.projectFolder, withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            showToast("Projeto salvo")
        } catch {
            showToast("Não foi possível salvar")
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let file = try? JSONDecoder().decode(ProjectFile.self, from: data) else { return }
        tracks = file.tracks
        bpm = file.bpm
        beatsPerBar = file.beatsPerBar
    }

    func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            if self?.toast == text { self?.toast = nil }
        }
    }
}
