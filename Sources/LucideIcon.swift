import SwiftUI

// MARK: - Lucide Icons (24x24 Official Vector Paths, 2px Round Stroke)

enum LucideIconName {
    case layers
    case gauge
    case activity
    case clock
    case calendar
    case terminal
    case messageSquare
    case chevronsUpDown
    case zap
    case refreshCw
    case power
    case sparkles
    case chevronRight
    case chevronDown
}

struct LucideIcon: View {
    let name: LucideIconName
    var size: CGFloat = 14
    var lineWidth: CGFloat = 1.85
    var filled: Bool = false

    var body: some View {
        ZStack {
            if filled {
                LucideShape(name: name)
                    .fill(.foreground.opacity(0.22))
            }
            LucideShape(name: name)
                .stroke(
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct LucideShape: Shape {
    let name: LucideIconName

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }
        let s = min(sx, sy)

        var p = Path()

        switch name {
        case .layers:
            // Top diamond
            p.move(to: pt(12, 2))
            p.addLine(to: pt(2, 7))
            p.addLine(to: pt(12, 12))
            p.addLine(to: pt(22, 7))
            p.closeSubpath()
            // Middle chevron
            p.move(to: pt(2, 12))
            p.addLine(to: pt(12, 17))
            p.addLine(to: pt(22, 12))
            // Bottom chevron
            p.move(to: pt(2, 17))
            p.addLine(to: pt(12, 22))
            p.addLine(to: pt(22, 17))

        case .gauge:
            // Outer arc: 150 deg -> 390 deg (clockwise in SwiftUI Y-down coords = false for top sweep)
            p.addArc(
                center: pt(12, 14),
                radius: 9.5 * s,
                startAngle: .degrees(150),
                endAngle: .degrees(30),
                clockwise: false
            )
            // Needle
            p.move(to: pt(12, 14))
            p.addLine(to: pt(16, 10))

        case .activity:
            p.move(to: pt(2, 12))
            p.addLine(to: pt(5.5, 12))
            p.addLine(to: pt(9, 3.5))
            p.addLine(to: pt(15, 20.5))
            p.addLine(to: pt(18.5, 12))
            p.addLine(to: pt(22, 12))

        case .clock:
            p.addEllipse(in: CGRect(x: rect.minX + 2 * sx, y: rect.minY + 2 * sy, width: 20 * sx, height: 20 * sy))
            p.move(to: pt(12, 6))
            p.addLine(to: pt(12, 12))
            p.addLine(to: pt(16, 14))

        case .calendar:
            p.addRoundedRect(
                in: CGRect(x: rect.minX + 3 * sx, y: rect.minY + 4 * sy, width: 18 * sx, height: 18 * sy),
                cornerSize: CGSize(width: 2.2 * sx, height: 2.2 * sy)
            )
            p.move(to: pt(8, 2))
            p.addLine(to: pt(8, 6))
            p.move(to: pt(16, 2))
            p.addLine(to: pt(16, 6))
            p.move(to: pt(3, 10))
            p.addLine(to: pt(21, 10))

        case .terminal:
            p.move(to: pt(4, 17))
            p.addLine(to: pt(10, 11))
            p.addLine(to: pt(4, 5))
            p.move(to: pt(12, 19))
            p.addLine(to: pt(20, 19))

        case .messageSquare:
            p.move(to: pt(21, 15))
            p.addQuadCurve(to: pt(19, 17), control: pt(21, 17))
            p.addLine(to: pt(7, 17))
            p.addLine(to: pt(3, 21))
            p.addLine(to: pt(3, 5))
            p.addQuadCurve(to: pt(5, 3), control: pt(3, 3))
            p.addLine(to: pt(19, 3))
            p.addQuadCurve(to: pt(21, 5), control: pt(21, 3))
            p.closeSubpath()

        case .chevronsUpDown:
            p.move(to: pt(7, 9))
            p.addLine(to: pt(12, 4))
            p.addLine(to: pt(17, 9))
            p.move(to: pt(7, 15))
            p.addLine(to: pt(12, 20))
            p.addLine(to: pt(17, 15))

        case .zap:
            p.move(to: pt(13, 2))
            p.addLine(to: pt(3, 14))
            p.addLine(to: pt(12, 14))
            p.addLine(to: pt(11, 22))
            p.addLine(to: pt(21, 10))
            p.addLine(to: pt(12, 10))
            p.closeSubpath()

        case .refreshCw:
            // Top-right arrow arc
            p.addArc(
                center: pt(12, 12),
                radius: 9 * s,
                startAngle: .degrees(180),
                endAngle: .degrees(342),
                clockwise: false
            )
            p.move(to: pt(21, 3))
            p.addLine(to: pt(21, 8))
            p.addLine(to: pt(16, 8))
            // Bottom-left arrow arc
            p.addArc(
                center: pt(12, 12),
                radius: 9 * s,
                startAngle: .degrees(0),
                endAngle: .degrees(162),
                clockwise: false
            )
            p.move(to: pt(3, 21))
            p.addLine(to: pt(3, 16))
            p.addLine(to: pt(8, 16))

        case .power:
            p.move(to: pt(12, 2))
            p.addLine(to: pt(12, 12))
            p.addArc(
                center: pt(12, 13),
                radius: 8.5 * s,
                startAngle: .degrees(-52),
                endAngle: .degrees(232),
                clockwise: false
            )

        case .sparkles:
            // Main 4-point star
            p.move(to: pt(11, 3))
            p.addQuadCurve(to: pt(19, 11), control: pt(12, 10))
            p.addQuadCurve(to: pt(11, 19), control: pt(12, 12))
            p.addQuadCurve(to: pt(3, 11), control: pt(10, 12))
            p.addQuadCurve(to: pt(11, 3), control: pt(10, 10))
            p.closeSubpath()
            // Accent plus
            p.move(to: pt(19, 16))
            p.addLine(to: pt(19, 21))
            p.move(to: pt(16.5, 18.5))
            p.addLine(to: pt(21.5, 18.5))

        case .chevronRight:
            p.move(to: pt(9, 18))
            p.addLine(to: pt(15, 12))
            p.addLine(to: pt(9, 6))

        case .chevronDown:
            p.move(to: pt(6, 9))
            p.addLine(to: pt(12, 15))
            p.addLine(to: pt(18, 9))
        }

        return p
    }
}
