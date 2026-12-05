import SwiftUI
import UniformTypeIdentifiers

enum Panel: String, Identifiable {
    case piano, mixer, settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .piano: return "Piano roll"
        case .mixer: return "Mixer"
        case .settings: return "Drum kits"
        }
    }

    /// Ponto de onde a janela "nasce", perto do botão do dock.
    var anchor: UnitPoint {
        switch self {
        case .piano: return UnitPoint(x: 0.42, y: 1)
        case .settings: return UnitPoint(x: 0.5, y: 1)
        case .mixer: return UnitPoint(x: 0.58, y: 1)
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var engine: AudioEngine
    @EnvironmentObject var store: ProjectStore
    @EnvironmentObject var kits: DrumKitStore

    @State private var panel: Panel?
    @State private var showImporter = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                TopBar(showImporter: $showImporter)
                ArrangementView(onOpenPiano: { panel = .piano })
            }

            VStack {
                Spacer()
                DockBar(panel: $panel).padding(.bottom, 14)
            }

            if let p = panel {
                PanelContainer(panel: p, showImporter: $showImporter, close: { panel = nil })
                    .transition(.scale(scale: 0.05, anchor: p.anchor).combined(with: .opacity))
                    .zIndex(2)
            }

            if let text = store.toast {
                VStack {
                    ToastView(text: text)
                    Spacer()
                }
                .padding(.top, 70)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(3)
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.82), value: panel)
        .animation(.easeOut(duration: 0.25), value: store.toast)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.audio, .folder, .zip],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                kits.importItems(urls)
            }
        }
        .onChange(of: kits.message) { message in
            if let message = message { store.showToast(message) }
        }
    }
}

struct DockBar: View {
    @Binding var panel: Panel?

    var body: some View {
        HStack(spacing: 34) {
            DockButton(symbol: "pianokeys", size: 66, active: panel == .piano) { toggle(.piano) }
            DockButton(symbol: "gearshape.fill", size: 76, active: panel == .settings) { toggle(.settings) }
            DockButton(symbol: "slider.vertical.3", size: 66, active: panel == .mixer) { toggle(.mixer) }
        }
    }

    private func toggle(_ p: Panel) {
        panel = (panel == p) ? nil : p
    }
}

struct DockButton: View {
    let symbol: String
    let size: CGFloat
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.4, weight: .medium))
                .foregroundColor(.white)
                .frame(width: size, height: size)
                .background(Circle().fill(Color(white: active ? 0.22 : 0.12)))
                .overlay(Circle().stroke(Color.white.opacity(active ? 0.35 : 0.08), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.6), radius: 10, y: 4)
        }
        .buttonStyle(PressStyle())
    }
}

struct PanelContainer: View {
    let panel: Panel
    @Binding var showImporter: Bool
    let close: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: close)

            GeometryReader { geo in
                VStack(spacing: 0) {
                    HStack {
                        Text(panel.title)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Button(action: close) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 26))
                                .foregroundColor(Color(white: 0.5))
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 48)

                    Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)

                    content
                }
                .frame(width: geo.size.width * 0.97, height: geo.size.height * 0.97)
                .background(RoundedRectangle(cornerRadius: 22).fill(Color(white: 0.08)))
                .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.1)))
                .clipShape(RoundedRectangle(cornerRadius: 22))
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch panel {
        case .piano: PianoRollView()
        case .mixer: MixerView()
        case .settings: SettingsView(showImporter: $showImporter)
        }
    }
}
