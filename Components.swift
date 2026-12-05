import SwiftUI

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct MSButton: View {
    let title: String
    let on: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(on ? Color.black : Color.white)
                .frame(width: 28, height: 26)
                .background(RoundedRectangle(cornerRadius: 7).fill(on ? tint : Color(white: 0.14)))
        }
        .buttonStyle(PressStyle())
    }
}

/// Anel de volume com uma linha ao lado, como na referência. Arraste para ajustar.
struct VolumeKnob: View {
    @Binding var value: Double
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(value))
                    .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 22, height: 22)
            Capsule().fill(Color.white.opacity(0.18)).frame(width: 26, height: 3)
        }
        .frame(width: 56, height: 30)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { v in
                value = min(1, max(0, Double(v.location.x / 56)))
            }
        )
    }
}

/// Fader vertical do mixer.
struct VFader: View {
    @Binding var value: Double
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let travel = max(1, geo.size.height - 26)
            let y = travel * CGFloat(value)
            ZStack(alignment: .bottom) {
                Capsule().fill(Color(white: 0.16)).frame(width: 8)
                Capsule().fill(color).frame(width: 8, height: y + 13)
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white)
                    .frame(width: 42, height: 26)
                    .overlay(Rectangle().fill(Color.black.opacity(0.35)).frame(width: 24, height: 2))
                    .offset(y: -y)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { v in
                    let raw = 1 - (v.location.y - 13) / travel
                    value = Double(min(1, max(0, raw)))
                }
            )
        }
    }
}

struct LevelMeter: View {
    let level: Float

    var body: some View {
        GeometryReader { geo in
            let db = 20 * log10(max(Double(level), 0.0001))
            let frac = CGFloat(min(1, max(0, (db + 60) / 60)))
            ZStack(alignment: .bottom) {
                Capsule().fill(Color(white: 0.16))
                Capsule()
                    .fill(LinearGradient(
                        colors: [Color.red, Color.yellow, Color.green],
                        startPoint: .top, endPoint: .bottom))
                    .frame(height: max(4, geo.size.height * frac))
            }
        }
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Capsule().fill(Color(white: 0.2)))
            .overlay(Capsule().stroke(Color.white.opacity(0.1)))
    }
}
