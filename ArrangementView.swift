import SwiftUI

struct ArrangementView: View {
    @EnvironmentObject var store: ProjectStore
    let onOpenPiano: () -> Void

    private let headerW: CGFloat = 186
    private let rulerH: CGFloat = 40

    var body: some View {
        GeometryReader { geo in
            let rowH = min(max((geo.size.height - rulerH) * 0.2, 54), 104)
            let barW = max(150, (geo.size.width - headerW) / 4.1)
            let bars = max(8, store.songBars + 4)

            HStack(alignment: .top, spacing: 0) {
                headers(rowH: rowH)

                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        GridBackground(barW: barW, bars: bars, rowH: rowH, rulerH: rulerH, rows: store.tracks.count)

                        VStack(spacing: 0) {
                            RulerView(barW: barW, bars: bars, stepsPerBar: store.stepsPerBar)
                                .frame(height: rulerH)
                            ForEach(store.tracks) { t in
                                TrackLane(track: t, barW: barW, onOpen: onOpenPiano)
                                    .frame(height: rowH)
                            }
                        }

                        PlayheadView(
                            barW: barW,
                            stepsPerBar: store.stepsPerBar,
                            songBars: store.songBars,
                            height: geo.size.height
                        )
                    }
                    .frame(width: barW * CGFloat(bars), height: geo.size.height, alignment: .topLeading)
                }
            }
        }
    }

    private func headers(rowH: CGFloat) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: rulerH)
            ForEach(store.tracks) { t in
                TrackHeader(track: t).frame(height: rowH)
            }
            Spacer(minLength: 0)
        }
        .frame(width: headerW)
    }
}

struct GridBackground: View {
    let barW: CGFloat
    let bars: Int
    let rowH: CGFloat
    let rulerH: CGFloat
    let rows: Int

    var body: some View {
        Canvas { ctx, size in
            for b in 0...bars {
                let x = CGFloat(b) * barW
                var p = Path()
                p.move(to: CGPoint(x: x, y: rulerH))
                p.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(p, with: .color(Color.white.opacity(0.07)), lineWidth: 1)
            }
            for r in 0...rows {
                let y = rulerH + CGFloat(r) * rowH
                var p = Path()
                p.move(to: CGPoint(x: 0, y: y))
                p.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(p, with: .color(Color.white.opacity(0.06)), lineWidth: 1)
            }
        }
    }
}

struct RulerView: View {
    @EnvironmentObject var engine: AudioEngine
    let barW: CGFloat
    let bars: Int
    let stepsPerBar: Int

    var body: some View {
        Canvas { ctx, size in
            for b in 0..<bars {
                let x = CGFloat(b) * barW
                var bar = Path()
                bar.move(to: CGPoint(x: x, y: 8))
                bar.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(bar, with: .color(Color.white.opacity(0.3)), lineWidth: 1)

                let label = Text("\(b + 1)")
                    .font(.system(size: 15))
                    .foregroundColor(Color.white.opacity(0.85))
                ctx.draw(label, at: CGPoint(x: x + 7, y: 12), anchor: .leading)

                for s in 1..<stepsPerBar {
                    let tx = x + barW * CGFloat(s) / CGFloat(stepsPerBar)
                    let h: CGFloat = s % 4 == 0 ? 11 : 5
                    var tick = Path()
                    tick.move(to: CGPoint(x: tx, y: size.height))
                    tick.addLine(to: CGPoint(x: tx, y: size.height - h))
                    ctx.stroke(tick, with: .color(Color.white.opacity(0.28)), lineWidth: 1)
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { v in
                let step = Double(v.location.x / barW) * Double(stepsPerBar)
                engine.seek(toStep: step)
            }
        )
    }
}

struct PlayheadView: View {
    @EnvironmentObject var engine: AudioEngine
    let barW: CGFloat
    let stepsPerBar: Int
    let songBars: Int
    let height: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !engine.isPlaying)) { _ in
            let loop = Double(max(1, songBars * stepsPerBar))
            let pos = engine.currentStep().truncatingRemainder(dividingBy: loop)
            let x = CGFloat(pos / Double(stepsPerBar)) * barW
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 1.5, height: height)
                    .offset(x: 8.25)
                Triangle()
                    .fill(Color.white)
                    .frame(width: 18, height: 14)
            }
            .offset(x: x - 9)
        }
        .allowsHitTesting(false)
    }
}

struct TrackHeader: View {
    @EnvironmentObject var store: ProjectStore
    let track: Track

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: track.kind.symbol)
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(track.kind.color)
                .frame(width: 38)

            VStack(alignment: .leading, spacing: 6) {
                Text(track.name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(track.kind.color)
                HStack(spacing: 5) {
                    MSButton(title: "M", on: track.muted, tint: Color.yellow) { store.toggleMute(track.id) }
                    MSButton(title: "S", on: track.solo, tint: Color.cyan) { store.toggleSolo(track.id) }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
        }
        .overlay(alignment: .bottomTrailing) {
            VolumeKnob(
                value: Binding(
                    get: { track.volume },
                    set: { store.setVolume(track.id, $0) }
                ),
                color: track.kind.color
            )
            .padding(.trailing, 8)
            .padding(.bottom, 6)
        }
        .contentShape(Rectangle())
        .onTapGesture { store.selectedTrackID = track.id }
    }
}

struct TrackLane: View {
    @EnvironmentObject var store: ProjectStore
    let track: Track
    let barW: CGFloat
    let onOpen: () -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture(count: 2).onEnded { v in
                            store.addClip(trackID: track.id, bar: Int(v.location.x / barW))
                        }
                    )

                ForEach(track.clips) { clip in
                    ClipView(
                        track: track,
                        clip: clip,
                        barW: barW,
                        selected: store.selectedClipID == clip.id,
                        onOpen: onOpen
                    )
                    .frame(width: barW * CGFloat(clip.bars) - 3, height: geo.size.height - 6)
                    .offset(x: barW * CGFloat(clip.startBar) + 1.5, y: 3)
                }
            }
        }
    }
}

struct ClipView: View {
    @EnvironmentObject var store: ProjectStore
    let track: Track
    let clip: Clip
    let barW: CGFloat
    let selected: Bool
    let onOpen: () -> Void

    @State private var dragX: CGFloat = 0

    var body: some View {
        let color = track.kind.color
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 7).fill(color.opacity(0.2))
            ClipPreview(kind: track.kind, clip: clip, stepsPerBar: store.stepsPerBar)
            RoundedRectangle(cornerRadius: 7)
                .stroke(color.opacity(selected ? 1 : 0.7), lineWidth: selected ? 2 : 1)
            Text(track.name)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(color)
                .padding(.leading, 12)
                .padding(.top, 6)
        }
        .offset(x: dragX)
        .zIndex(dragX == 0 ? 0 : 1)
        .onTapGesture(count: 2) {
            store.selectClip(trackID: track.id, clipID: clip.id)
            onOpen()
        }
        .onTapGesture {
            store.selectClip(trackID: track.id, clipID: clip.id)
        }
        .gesture(
            DragGesture(minimumDistance: 14)
                .onChanged { v in dragX = v.translation.width }
                .onEnded { v in
                    let delta = Int((v.translation.width / barW).rounded())
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { dragX = 0 }
                    if delta != 0 {
                        store.moveClip(trackID: track.id, clipID: clip.id, deltaBars: delta)
                    }
                }
        )
        .contextMenu {
            Button {
                store.selectClip(trackID: track.id, clipID: clip.id)
                onOpen()
            } label: { Label("Editar notas", systemImage: "pianokeys") }
            Button {
                store.resizeClip(trackID: track.id, clipID: clip.id, delta: 1)
            } label: { Label("Mais um compasso", systemImage: "plus") }
            Button {
                store.resizeClip(trackID: track.id, clipID: clip.id, delta: -1)
            } label: { Label("Menos um compasso", systemImage: "minus") }
            Button {
                store.duplicateClip(trackID: track.id, clipID: clip.id)
            } label: { Label("Duplicar", systemImage: "plus.square.on.square") }
            Button(role: .destructive) {
                store.deleteClip(trackID: track.id, clipID: clip.id)
            } label: { Label("Apagar clipe", systemImage: "trash") }
        }
    }
}

struct ClipPreview: View {
    let kind: TrackKind
    let clip: Clip
    let stepsPerBar: Int

    var body: some View {
        Canvas { ctx, size in
            let total = CGFloat(max(1, clip.bars * stepsPerBar))
            let color = kind.color

            switch kind {
            case .fx:
                var p = Path()
                p.move(to: CGPoint(x: 0, y: size.height * 0.88))
                for i in 0...60 {
                    let t = Double(i) / 60.0
                    let x = size.width * CGFloat(t)
                    let y = size.height * CGFloat(0.88 - 0.62 * sin(t * Double.pi * 0.9))
                    p.addLine(to: CGPoint(x: x, y: y))
                }
                ctx.stroke(p, with: .color(color), lineWidth: 2)

            case .drums:
                for n in clip.notes {
                    let x = CGFloat(n.step) / total * size.width
                    let rect = CGRect(x: x, y: size.height * 0.5 - 8, width: 2.5, height: 16)
                    ctx.fill(Path(rect), with: .color(color))
                }

            default:
                let pitches = clip.notes.map { $0.pitch }
                guard let lo = pitches.min(), let hi = pitches.max() else { return }
                let span = CGFloat(max(1, hi - lo))
                for n in clip.notes {
                    let x = CGFloat(n.step) / total * size.width
                    let w = max(3, CGFloat(n.length) / total * size.width - 1)
                    let frac = CGFloat(n.pitch - lo) / span
                    let y = size.height * 0.32 + (1 - frac) * size.height * 0.5
                    let rect = CGRect(x: x, y: y, width: w, height: 4)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(color))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
