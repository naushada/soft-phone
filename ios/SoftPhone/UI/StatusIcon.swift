import SwiftUI

/// Shape and colour both say the state (SPEC.md section 4): slash, spinner, check, exclamation mark.
struct StatusIcon: View {
    let state: Registration
    var size: CGFloat = 28

    var body: some View {
        Group {
            if case .registering = state {
                ProgressView().tint(Color(red: 0.98, green: 0.66, blue: 0.15)).frame(width: size, height: size)
            } else {
                Canvas { context, area in
                    let w = area.width, h = area.height, line = w * 0.1
                    context.fill(Path(ellipseIn: CGRect(origin: .zero, size: area)), with: .color(color))
                    let stroke = StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round)
                    switch state {
                    case .registered:
                        var p = Path()
                        p.move(to: CGPoint(x: w * 0.28, y: h * 0.52))
                        p.addLine(to: CGPoint(x: w * 0.43, y: h * 0.67))
                        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.34))
                        context.stroke(p, with: .color(.white), style: stroke)
                    case .failed:
                        var p = Path()
                        p.move(to: CGPoint(x: w * 0.5, y: h * 0.25))
                        p.addLine(to: CGPoint(x: w * 0.5, y: h * 0.58))
                        context.stroke(p, with: .color(.white), style: stroke)
                        let r = w * 0.06
                        context.fill(Path(ellipseIn: CGRect(x: w * 0.5 - r, y: h * 0.75 - r, width: 2 * r, height: 2 * r)), with: .color(.white))
                    default:
                        var p = Path()
                        p.move(to: CGPoint(x: w * 0.28, y: h * 0.72))
                        p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.28))
                        context.stroke(p, with: .color(.white), style: stroke)
                    }
                }
                .frame(width: size, height: size)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(state.label)
    }

    private var color: Color {
        switch state {
        case .registered: return Color(red: 0.18, green: 0.49, blue: 0.20)
        case .failed: return Color(red: 0.78, green: 0.16, blue: 0.16)
        default: return Color(white: 0.46)
        }
    }
}
