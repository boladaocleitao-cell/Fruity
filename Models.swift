import SwiftUI

enum TrackKind: String, Codable, CaseIterable {
    case piano, bass, drums, fx

    var color: Color {
        switch self {
        case .piano: return Color(red: 0.05, green: 0.58, blue: 1.0)
        case .bass:  return Color(red: 0.66, green: 0.32, blue: 1.0)
        case .drums: return Color(red: 0.12, green: 0.86, blue: 0.38)
        case .fx:    return Color(red: 1.0, green: 0.47, blue: 0.08)
        }
    }

    var symbol: String {
        switch self {
        case .piano: return "pianokeys"
        case .bass:  return "waveform"
        case .drums: return "square.grid.3x3.fill"
        case .fx:    return "waveform.path"
        }
    }

    /// Faixa de notas MIDI (ou de pads, de 0 a 15, na bateria).
    var pitchRange: ClosedRange<Int> {
        switch self {
        case .piano: return 48...84
        case .bass:  return 24...60
        case .drums: return 0...15
        case .fx:    return 48...84
        }
    }
}

struct Note: Identifiable, Codable, Hashable {
    var id = UUID()
    var step: Int       // posição em 16avos, a partir do início do clipe
    var length: Int     // duração em 16avos
    var pitch: Int      // nota MIDI (ou número do pad na bateria)
}

struct Clip: Identifiable, Codable, Hashable {
    var id = UUID()
    var startBar: Int
    var bars: Int
    var notes: [Note]
}

struct Track: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var kind: TrackKind
    var clips: [Clip]
    var volume: Double = 0.8
    var muted = false
    var solo = false
}

extension Track {
    static func blank() -> [Track] {
        [
            Track(name: "Piano", kind: .piano, clips: []),
            Track(name: "808", kind: .bass, clips: []),
            Track(name: "Drums", kind: .drums, clips: []),
            Track(name: "FX", kind: .fx, clips: [])
        ]
    }

    /// Projeto de exemplo, parecido com a imagem de referência.
    static func defaults() -> [Track] {
        let chords: [[Int]] = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
        let roots: [Int] = [45, 41, 36, 43]
        let bassRhythm: [(Int, Int)] = [(0, 3), (3, 1), (6, 2), (10, 2), (14, 2)]
        var piano: [Note] = []
        var bass: [Note] = []
        var drums: [Note] = []

        for bar in 0..<4 {
            let o = bar * 16
            let c = chords[bar]
            piano.append(Note(step: o, length: 6, pitch: c[0] + 12))
            piano.append(Note(step: o + 6, length: 4, pitch: c[1] + 12))
            piano.append(Note(step: o + 10, length: 6, pitch: c[2] + 12))

            let root = roots[bar] - 12
            for (s, l) in bassRhythm {
                bass.append(Note(step: o + s, length: l, pitch: root))
            }

            for s in [0, 7, 10] { drums.append(Note(step: o + s, length: 1, pitch: 0)) }
            for s in [4, 12] { drums.append(Note(step: o + s, length: 1, pitch: 1)) }
            drums.append(Note(step: o + 12, length: 1, pitch: 2))
            for s in stride(from: 0, to: 16, by: 2) { drums.append(Note(step: o + s, length: 1, pitch: 3)) }
            drums.append(Note(step: o + 15, length: 1, pitch: 4))
        }

        return [
            Track(name: "Piano", kind: .piano, clips: [Clip(startBar: 0, bars: 4, notes: piano)]),
            Track(name: "808", kind: .bass, clips: [Clip(startBar: 0, bars: 4, notes: bass)]),
            Track(name: "Drums", kind: .drums, clips: [Clip(startBar: 0, bars: 4, notes: drums)]),
            Track(name: "FX", kind: .fx, clips: [Clip(startBar: 0, bars: 3, notes: [Note(step: 0, length: 48, pitch: 60)])])
        ]
    }
}
