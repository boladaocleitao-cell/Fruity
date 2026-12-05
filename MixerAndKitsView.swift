import SwiftUI

// MARK: - Mixer

struct MixerView: View {
    @EnvironmentObject var store: ProjectStore

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(store.tracks) { t in
                    ChannelStrip(track: t)
                }
                Rectangle().fill(Color.white.opacity(0.1)).frame(width: 1)
                MasterStrip()
            }
            .padding(16)
            .frame(maxHeight: .infinity)
        }
    }
}

struct ChannelStrip: View {
    @EnvironmentObject var store: ProjectStore
    let track: Track

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: track.kind.symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(track.kind.color)
            Text(track.name)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
            HStack(spacing: 5) {
                MSButton(title: "M", on: track.muted, tint: Color.yellow) { store.toggleMute(track.id) }
                MSButton(title: "S", on: track.solo, tint: Color.cyan) { store.toggleSolo(track.id) }
            }
            VFader(
                value: Binding(
                    get: { track.volume },
                    set: { store.setVolume(track.id, $0) }
                ),
                color: track.kind.color
            )
            .frame(width: 60)
            Text("\(Int(track.volume * 100))")
                .font(.system(size: 12))
                .foregroundColor(.gray)
        }
        .frame(width: 78)
    }
}

struct MasterStrip: View {
    @EnvironmentObject var engine: AudioEngine

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 18))
                .foregroundColor(.white)
            Text("Master")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
            Spacer().frame(height: 26)
            HStack(spacing: 8) {
                LevelMeter(level: engine.masterLevel)
                    .frame(width: 12)
                VFader(
                    value: Binding(
                        get: { Double(engine.masterVolume) },
                        set: { engine.masterVolume = Float($0) }
                    ),
                    color: Color.white
                )
                .frame(width: 60)
            }
            Text("\(Int(engine.masterVolume * 100))")
                .font(.system(size: 12))
                .foregroundColor(.gray)
        }
        .frame(width: 100)
    }
}

// MARK: - Drum kits

struct SettingsView: View {
    @EnvironmentObject var kits: DrumKitStore
    @EnvironmentObject var engine: AudioEngine
    @Binding var showImporter: Bool

    private let green = Color(red: 0.12, green: 0.86, blue: 0.38)

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            kitList.frame(width: 300)
            padGrid
        }
        .padding(16)
    }

    private var kitList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { showImporter = true } label: {
                Label("Importar do app Arquivos", systemImage: "folder.badge.plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 12).fill(green))
            }
            .buttonStyle(PressStyle())

            Text("Aceita pastas, .zip e áudios (.wav, .mp3, .aif, .m4a). Também dá para soltar os kits em Arquivos › Neste iPhone › Batida › DrumKits e tocar em Atualizar.")
                .font(.system(size: 12))
                .foregroundColor(.gray)

            HStack {
                Text("Kits")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.gray)
                Spacer()
                Button("Atualizar") { kits.refresh() }
                    .font(.system(size: 13))
            }

            ScrollView {
                VStack(spacing: 6) {
                    kitRow(title: "Kit padrão (sintetizado)", subtitle: "8 sons embutidos", selected: kits.selected == nil) {
                        kits.apply(nil)
                    }
                    ForEach(kits.kits) { k in
                        kitRow(title: k.id, subtitle: "\(k.count) sons", selected: kits.selected == k.id) {
                            kits.apply(k)
                        }
                        .contextMenu {
                            Button(role: .destructive) { kits.delete(k) } label: {
                                Label("Apagar kit", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }

    private func kitRow(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundColor(.gray)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(green)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: selected ? 0.17 : 0.12)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(selected ? green.opacity(0.7) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    private var padGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Pads do kit (toque para ouvir)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.gray)
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(0..<16, id: \.self) { i in
                        Button { engine.preview(kind: .drums, pitch: i) } label: {
                            Text(i < kits.padNames.count ? kits.padNames[i] : "—")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                                .padding(4)
                                .frame(maxWidth: .infinity, minHeight: 56)
                                .background(RoundedRectangle(cornerRadius: 10).fill(green.opacity(0.2)))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(green.opacity(0.55), lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
    }
}
