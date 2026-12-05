import SwiftUI

struct PianoRollView: View {
    @EnvironmentObject var store: ProjectStore
    @EnvironmentObject var engine: AudioEngine
    @EnvironmentObject var kits: DrumKitStore

    private let stepW: CGFloat = 30
    private let rowH: CGFloat = 26
    private let keyW: CGFloat = 78
    private let rulerH: CGFloat = 28

    struct NoteDrag {
        var id: UUID
        var startStep: Int
        var startPitch: Int
        var startLength: Int
    }

    @State private var drag: NoteDrag?

    private var trackIndex: Int? {
        if let id = store.selectedTrackID,
           let i = store.tracks.firstIndex(where: { $0.id == id }) { return i }
        return store.tracks.indices.first
    }

    private var clipIndex: Int? {
        guard let ti = trackIndex else { return nil }
        let clips = store.tracks[ti].clips
        if let id = store.selectedClipID,
           let ci = clips.firstIndex(where: { $0.id == id }) { return ci }
        return clips.indices.first
    }

    var body: some View {
        Group {
            if let ti = trackIndex {
                let track = store.tracks[ti]
                if let ci = clipIndex {
                    editor(track: track, clip: track.clips[ci], ti: ti, ci: ci)
                } else {
                    VStack(spacing: 14) {
                        trackChips(selected: track.id)
                            .padding(.horizontal, 14)
                            .padding(.top, 10)
                        Spacer()
                        Text("Esta pista ainda não tem clipes.\nDê dois toques numa pista para criar um.")
                            .multilineTextAlignment(.center)
                            .foregroundColor(.gray)
                        Spacer()
                    }
                }
            } else {
                Text("Sem pistas").foregroundColor(.gray)
            }
        }
    }

    // MARK: Barra de cima

    private func trackChips(selected: UUID) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(store.tracks) { t in
                    let isSelected = t.id == selected
                    Button {
                        store.selectedTrackID = t.id
                        store.selectedClipID = t.clips.first?.id
                    } label: {
                        Text(t.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(isSelected ? Color.black : t.kind.color)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(Capsule().fill(isSelected ? t.kind.color : t.kind.color.opacity(0.15)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private func topBar(track: Track, clip: Clip) -> some View {
        HStack(spacing: 12) {
            trackChips(selected: track.id)

            if track.clips.count > 1 {
                Menu {
                    ForEach(Array(track.clips.enumerated()), id: \.element.id) { idx, c in
                        Button("Clipe \(idx + 1) · compasso \(c.startBar + 1)") {
                            store.selectedClipID = c.id
                        }
                    }
                } label: {
                    Label("Clipe", systemImage: "square.stack")
                        .font(.system(size: 14, weight: .medium))
                }
            }

            HStack(spacing: 8) {
                Button { store.resizeClip(trackID: track.id, clipID: clip.id, delta: -1) } label: {
                    Image(systemName: "minus.circle.fill").font(.system(size: 22))
                }
                Text("\(clip.bars) comp.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                    .frame(minWidth: 54)
                Button { store.resizeClip(trackID: track.id, clipID: clip.id, delta: 1) } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 22))
                }
            }
            .foregroundColor(Color(white: 0.75))

            Button { engine.toggleRecord() } label: {
                Circle()
                    .fill(Color.red)
                    .frame(width: 16, height: 16)
                    .opacity(engine.isRecording ? 1 : 0.6)
                    .frame(width: 40, height: 32)
                    .background(Capsule().fill(Color(white: 0.14)))
                    .overlay(Capsule().stroke(Color.red.opacity(engine.isRecording ? 0.9 : 0), lineWidth: 2))
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: Editor

    private func editor(track: Track, clip: Clip, ti: Int, ci: Int) -> some View {
        let pitches = Array(track.kind.pitchRange.reversed())
        let steps = clip.bars * store.stepsPerBar

        return VStack(spacing: 0) {
            topBar(track: track, clip: clip)

            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: true) {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            Color(white: 0.12).frame(width: keyW, height: rulerH)
                            ForEach(pitches, id: \.self) { p in
                                keyCell(p, track: track, clip: clip, ti: ti, ci: ci, steps: steps)
                                    .frame(width: keyW, height: rowH)
                                    .id(p)
                            }
                        }

                        ScrollView(.horizontal, showsIndicators: true) {
                            VStack(spacing: 0) {
                                ruler(bars: clip.bars)
                                    .frame(width: CGFloat(steps) * stepW, height: rulerH)
                                grid(track: track, clip: clip, pitches: pitches, steps: steps, ti: ti, ci: ci)
                            }
                        }
                    }
                }
                .onAppear {
                    if track.kind != .drums {
                        proxy.scrollTo(track.kind == .bass ? 40 : 72, anchor: .center)
                    }
                }
            }
        }
    }

    private func isBlackKey(_ pitch: Int) -> Bool {
        [1, 3, 6, 8, 10].contains(pitch % 12)
    }

    private func keyCell(_ p: Int, track: Track, clip: Clip, ti: Int, ci: Int, steps: Int) -> some View {
        let isDrum = track.kind == .drums
        let black = !isDrum && isBlackKey(p)
        let label: String
        if isDrum {
            label = p < kits.padNames.count ? kits.padNames[p] : "Pad \(p + 1)"
        } else if p % 12 == 0 {
            label = "C\(p / 12 - 1)"
        } else {
            label = ""
        }

        return ZStack(alignment: .leading) {
            Rectangle().fill(isDrum ? Color(white: 0.16) : (black ? Color(white: 0.1) : Color(white: 0.86)))
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(isDrum ? Color.white : (black ? Color.gray : Color.black.opacity(0.7)))
                .lineLimit(1)
                .padding(.leading, 6)
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.black.opacity(0.35)).frame(height: 1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            tapKey(p, track: track, clip: clip, ti: ti, ci: ci, steps: steps)
        }
    }

    private func tapKey(_ p: Int, track: Track, clip: Clip, ti: Int, ci: Int, steps: Int) {
        engine.preview(kind: track.kind, pitch: p)
        guard engine.isRecording, engine.isPlaying else { return }
        let loop = Double(max(1, store.songBars * store.stepsPerBar))
        let pos = engine.currentStep().truncatingRemainder(dividingBy: loop)
            - Double(clip.startBar * store.stepsPerBar)
        let s = Int(pos.rounded())
        guard s >= 0, s < steps else { return }
        if clip.notes.contains(where: { $0.step == s && $0.pitch == p }) { return }
        store.beginEdit()
        store.tracks[ti].clips[ci].notes.append(Note(step: s, length: 1, pitch: p))
    }

    private func ruler(bars: Int) -> some View {
        let perBar = store.stepsPerBar
        return Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.12)))
            for b in 0..<bars {
                let x = CGFloat(b * perBar) * stepW
                var line = Path()
                line.move(to: CGPoint(x: x, y: 4))
                line.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(line, with: .color(Color.white.opacity(0.3)), lineWidth: 1)
                let label = Text("\(b + 1)")
                    .font(.system(size: 13))
                    .foregroundColor(Color.white.opacity(0.8))
                ctx.draw(label, at: CGPoint(x: x + 6, y: 13), anchor: .leading)
            }
        }
    }

    // MARK: Grade

    private func grid(track: Track, clip: Clip, pitches: [Int], steps: Int, ti: Int, ci: Int) -> some View {
        let range = track.kind.pitchRange
        let perBar = store.stepsPerBar
        let isDrum = track.kind == .drums
        let width = CGFloat(steps) * stepW
        let height = CGFloat(pitches.count) * rowH

        return ZStack(alignment: .topLeading) {
            Canvas { ctx, size in
                for (i, p) in pitches.enumerated() {
                    let y = CGFloat(i) * rowH
                    if !isDrum && isBlackKey(p) {
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: rowH)),
                                 with: .color(Color.black.opacity(0.28)))
                    }
                    var line = Path()
                    line.move(to: CGPoint(x: 0, y: y + rowH))
                    line.addLine(to: CGPoint(x: size.width, y: y + rowH))
                    ctx.stroke(line, with: .color(Color.white.opacity(0.05)), lineWidth: 1)
                }
                for s in 0...steps {
                    let x = CGFloat(s) * stepW
                    let strong = s % perBar == 0
                    let beat = s % 4 == 0
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: 0))
                    line.addLine(to: CGPoint(x: x, y: size.height))
                    let alpha = strong ? 0.28 : (beat ? 0.12 : 0.05)
                    ctx.stroke(line, with: .color(Color.white.opacity(alpha)), lineWidth: 1)
                }
            }

            ForEach(clip.notes) { n in
                noteView(n, track: track, ti: ti, ci: ci, range: range, maxStep: steps)
            }

            PianoPlayhead(
                clipStart: clip.startBar * perBar,
                steps: steps,
                stepW: stepW,
                height: height
            )
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(
            SpatialTapGesture().onEnded { v in
                addNote(at: v.location, track: track, ti: ti, ci: ci, range: range, maxStep: steps)
            }
        )
        .animation(.spring(response: 0.25, dampingFraction: 0.75), value: clip.notes.count)
    }

    private func addNote(at p: CGPoint, track: Track, ti: Int, ci: Int, range: ClosedRange<Int>, maxStep: Int) {
        let step = Int(p.x / stepW)
        let pitch = range.upperBound - Int(p.y / rowH)
        guard step >= 0, step < maxStep, pitch >= range.lowerBound, pitch <= range.upperBound else { return }
        let length = min(track.kind == .drums ? 1 : 2, maxStep - step)
        store.beginEdit()
        store.tracks[ti].clips[ci].notes.append(Note(step: step, length: length, pitch: pitch))
        engine.preview(kind: track.kind, pitch: pitch)
    }

    // MARK: Notas

    private func noteView(_ n: Note, track: Track, ti: Int, ci: Int, range: ClosedRange<Int>, maxStep: Int) -> some View {
        let w = CGFloat(n.length) * stepW - 2
        let x = CGFloat(n.step) * stepW + 1
        let y = CGFloat(range.upperBound - n.pitch) * rowH + 1.5
        let color = track.kind.color

        return ZStack(alignment: .trailing) {
            RoundedRectangle(cornerRadius: 5)
                .fill(color)
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.black.opacity(0.25), lineWidth: 1))
                .contentShape(Rectangle())
                .onTapGesture { deleteNote(n.id, ti: ti, ci: ci) }
                .gesture(moveGesture(n, track: track, ti: ti, ci: ci, range: range, maxStep: maxStep))

            Rectangle()
                .fill(Color.black.opacity(0.22))
                .frame(width: 8)
                .padding(.vertical, 3)
                .padding(.trailing, 2)
                .allowsHitTesting(false)

            Color.clear
                .frame(width: 18)
                .contentShape(Rectangle())
                .gesture(resizeGesture(n, ti: ti, ci: ci, maxStep: maxStep))
        }
        .frame(width: max(w, 8), height: rowH - 3)
        .offset(x: x, y: y)
        .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
    }

    private func noteIndex(_ id: UUID, ti: Int, ci: Int) -> Int? {
        guard store.tracks.indices.contains(ti),
              store.tracks[ti].clips.indices.contains(ci) else { return nil }
        return store.tracks[ti].clips[ci].notes.firstIndex(where: { $0.id == id })
    }

    private func deleteNote(_ id: UUID, ti: Int, ci: Int) {
        guard let ni = noteIndex(id, ti: ti, ci: ci) else { return }
        store.beginEdit()
        store.tracks[ti].clips[ci].notes.remove(at: ni)
    }

    private func moveGesture(_ n: Note, track: Track, ti: Int, ci: Int, range: ClosedRange<Int>, maxStep: Int) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in
                if drag == nil || drag?.id != n.id {
                    store.beginEdit()
                    drag = NoteDrag(id: n.id, startStep: n.step, startPitch: n.pitch, startLength: n.length)
                }
                guard let d = drag, let ni = noteIndex(d.id, ti: ti, ci: ci) else { return }
                let length = store.tracks[ti].clips[ci].notes[ni].length
                let dStep = Int((v.translation.width / stepW).rounded())
                let dRow = Int((v.translation.height / rowH).rounded())
                let newStep = max(0, min(d.startStep + dStep, maxStep - length))
                let newPitch = max(range.lowerBound, min(range.upperBound, d.startPitch - dRow))
                if newPitch != store.tracks[ti].clips[ci].notes[ni].pitch {
                    engine.preview(kind: track.kind, pitch: newPitch)
                }
                store.tracks[ti].clips[ci].notes[ni].step = newStep
                store.tracks[ti].clips[ci].notes[ni].pitch = newPitch
            }
            .onEnded { _ in drag = nil }
    }

    private func resizeGesture(_ n: Note, ti: Int, ci: Int, maxStep: Int) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { v in
                if drag == nil || drag?.id != n.id {
                    store.beginEdit()
                    drag = NoteDrag(id: n.id, startStep: n.step, startPitch: n.pitch, startLength: n.length)
                }
                guard let d = drag, let ni = noteIndex(d.id, ti: ti, ci: ci) else { return }
                let delta = Int((v.translation.width / stepW).rounded())
                let newLength = max(1, min(d.startLength + delta, maxStep - d.startStep))
                store.tracks[ti].clips[ci].notes[ni].length = newLength
            }
            .onEnded { _ in drag = nil }
    }
}

struct PianoPlayhead: View {
    @EnvironmentObject var engine: AudioEngine
    @EnvironmentObject var store: ProjectStore
    let clipStart: Int
    let steps: Int
    let stepW: CGFloat
    let height: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !engine.isPlaying)) { _ in
            let loop = Double(max(1, store.songBars * store.stepsPerBar))
            let pos = engine.currentStep().truncatingRemainder(dividingBy: loop) - Double(clipStart)
            let visible = pos >= 0 && pos < Double(steps)
            Rectangle()
                .fill(Color.white)
                .frame(width: 1.5, height: height)
                .offset(x: CGFloat(pos) * stepW)
                .opacity(visible ? 1 : 0)
        }
        .allowsHitTesting(false)
    }
}
