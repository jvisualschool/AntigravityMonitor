import SwiftUI
import AppKit

// MARK: - Retina Menu Bar Ring Icon Renderer

enum MenuBarRingRenderer {
    static func makeImage(fraction: Double, isQuotaRemaining: Bool) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }

            let clamped = min(1.0, max(0.0, fraction))
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let lineWidth: CGFloat = 2.2
            let radius = (min(rect.width, rect.height) - lineWidth) / 2.0 - 0.5

            // Background track ring
            ctx.setLineWidth(lineWidth)
            ctx.setStrokeColor(NSColor.labelColor.withAlphaComponent(0.26).cgColor)
            ctx.addArc(center: center, radius: radius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
            ctx.strokePath()

            // Active colored arc (starts at 12 o'clock, sweeps clockwise)
            let strokeColor: NSColor
            if isQuotaRemaining {
                if clamped > 0.50 {
                    strokeColor = NSColor(srgbRed: 0.34, green: 0.72, blue: 0.31, alpha: 1.0)
                } else if clamped > 0.20 {
                    strokeColor = NSColor(srgbRed: 0.94, green: 0.62, blue: 0.16, alpha: 1.0)
                } else {
                    strokeColor = NSColor(srgbRed: 0.90, green: 0.28, blue: 0.25, alpha: 1.0)
                }
            } else {
                if clamped < 0.65 {
                    strokeColor = NSColor(srgbRed: 0.34, green: 0.72, blue: 0.31, alpha: 1.0)
                } else if clamped < 0.85 {
                    strokeColor = NSColor(srgbRed: 0.94, green: 0.62, blue: 0.16, alpha: 1.0)
                } else {
                    strokeColor = NSColor(srgbRed: 0.90, green: 0.28, blue: 0.25, alpha: 1.0)
                }
            }

            if clamped > 0.005 {
                let startAngle = CGFloat.pi / 2.0
                let endAngle = startAngle - CGFloat(clamped) * 2.0 * .pi
                ctx.setLineWidth(lineWidth)
                ctx.setLineCap(.round)
                ctx.setStrokeColor(strokeColor.cgColor)
                ctx.addArc(
                    center: center,
                    radius: radius,
                    startAngle: startAngle,
                    endAngle: endAngle,
                    clockwise: true
                )
                ctx.strokePath()
            }

            return true
        }
        image.isTemplate = false
        return image
    }
}

// MARK: - App Entry Point

@main
struct AntigravityMonitorApp: App {
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            let metric = store.menuBarMetric
            HStack(spacing: 5) {
                Image(nsImage: MenuBarRingRenderer.makeImage(
                    fraction: metric.fraction,
                    isQuotaRemaining: metric.isQuotaRemaining
                ))
                Text(metric.percentText)
                    .font(.system(size: 12.5, weight: .medium))
                    .monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)
    }
}
