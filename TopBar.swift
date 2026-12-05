import SwiftUI

struct TopBar: View {
    @EnvironmentObject var engine: AudioEngine
    @EnvironmentObject var store: ProjectStore
    @Binding var showImporter: Bool
    @State private var showBPM = false

    var body: some View {
        HStack(spacing: 10) {
            logo
            transport
            divider
            bpmButton
            divider
            sigMenu
            divider
            metronomeButton
            Spacer(minLength: 4)
            historyButtons
            saveButton
            menuButton
        }
        .padding(.horizontal, 14)
        .frame(height: 64)
        .background(Color.black)
    }

    private var divider: some View {
        Rectangle().fill(Color(white: 0.2)).frame(width: 1, height: 40)
    }

    private var logo: some View {
        Image("Logo")
            .resizable()
            .scaledToFit()
            .padding(9)
            .frame(width: 46, height: 46)
            .background(Circle().fill(Color(white: 0.12)))
    }

    private func capsuleIcon(_ name: String, width: CGFloat, tint: Color = .white) -> some View {
        Image(systemName: name)
            .font(.system(size: 20, weight: .medium))
            .foregroundColor(tint)
            .frame(width: width, height: 46)
            .background(Capsule().fill(Color(white: 0.11)))
    }

    private var transport: some View {
        HStack(spacing: 8) {
            Button {
                if engine.isPlaying { engine.pause() } else { engine.play() }
            } label: {
                capsuleIcon(engine.isPlaying ? "pause.fill" : "play.fill", width: 76)
            }
            .buttonStyle(PressStyle())

            Button { engine.stop() } label: {
                capsuleIcon("stop.fill", width: 62, tint: Color(white: 0.7))
            }
            .buttonStyle(PressStyle())

            Button { engine.toggleRecord() } label: { recordLabel }
                .buttonStyle(PressStyle())
        }
    }

    private var recordLabel: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 20, height: 20)
            .opacity(engine.isRecording ? 1 : 0.7)
            .frame(width: 62, height: 46)
            .background(Capsule().fill(Color(white: 0.11)))
            .overlay(Capsule().stroke(Color.red.opacity(engine.isRecording ? 0.9 : 0.25), lineWidth: 2))
    }

    private var bpmButton: some View {
        VStack(spacing: 0) {
            Text("\(Int(store.bpm))")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(.white)
            Text("BPM")
                .font(.system(size: 13))
                .foregroundColor(.gray)
        }
        .frame(width: 60)
        .contentShape(Rectangle())
        .onTapGesture { showBPM = true }
        .popover(isPresented: $showBPM) {
            BPMPopover()
                .environmentObject(store)
                .presentationCompactAdaptation(.popover)
        }
    }

    private var sigMenu: some View {
        Menu {
            ForEach([3, 4, 5], id: \.self) { n in
                Button("\(n)/4") { store.beatsPerBar = n }
            }
        } label: {
            VStack(spacing: 0) {
                Text("\(store.beatsPerBar)/4")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white)
                Text("SIG")
                    .font(.system(size: 13))
                    .foregroundColor(.gray)
            }
            .frame(width: 54)
        }
    }

    private var metronomeButton: some View {
        Button { store.metronome.toggle() } label: {
            Image(systemName: "metronome")
                .font(.system(size: 22))
                .foregroundColor(store.metronome ? Color(red: 0.12, green: 0.86, blue: 0.38) : Color(white: 0.75))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(PressStyle())
    }

    private var historyButtons: some View {
        HStack(spacing: 2) {
            Button { store.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 20))
                    .foregroundColor(store.canUndo ? Color.white : Color(white: 0.3))
                    .frame(width: 38, height: 44)
            }
            Button { store.redo() } label: {
                Image(systemName: "arrow.uturn.forward")
                    .font(.system(size: 20))
                    .foregroundColor(store.canRedo ? Color.white : Color(white: 0.3))
                    .frame(width: 38, height: 44)
            }
        }
    }

    private var saveButton: some View {
        Button { store.save() } label: {
            Text("Salvar")
                .font(.system(size: 17, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 20)
                .frame(height: 46)
                .background(Capsule().fill(Color(white: 0.11)))
        }
        .buttonStyle(PressStyle())
    }

    private var menuButton: some View {
        Menu {
            Button { showImporter = true } label: {
                Label("Importar drum kit…", systemImage: "square.and.arrow.down")
            }
            Button(role: .destructive) { store.clearProject() } label: {
                Label("Projeto em branco", systemImage: "doc")
            }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 22, weight: .medium))
                .foregroundColor(.white)
                .frame(width: 40, height: 44)
        }
    }
}

struct BPMPopover: View {
    @EnvironmentObject var store: ProjectStore

    var body: some View {
        VStack(spacing: 14) {
            Text("\(Int(store.bpm)) BPM")
                .font(.system(size: 28, weight: .semibold))
            HStack(spacing: 14) {
                Button { store.bpm = max(60, store.bpm - 1) } label: {
                    Image(systemName: "minus.circle.fill").font(.system(size: 30))
                }
                Slider(value: $store.bpm, in: 60...200, step: 1)
                    .frame(width: 220)
                Button { store.bpm = min(200, store.bpm + 1) } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 30))
                }
            }
        }
        .padding(20)
        .frame(width: 340)
        .preferredColorScheme(.dark)
    }
}
