import SwiftUI
import TycoonCore

/// The animated sea floor at the top of the screen. Businesses appear in it as you open them.
/// Positions use a 360 × 240 design canvas (the same one the web demo uses),
/// scaled to fill the space and pinned to the bottom center.
struct UnderseaScene: View {
    let owned: [Int]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Placement: Identifiable {
        let business: Int
        let x, y, size: Double
        var bobs = false
        var bobDelay: Double = 0
        var id: Int { business }
    }

    // Back to front.
    private static let placements: [Placement] = [
        Placement(business: 7, x: 196, y: 104, size: 100),
        Placement(business: 5, x: 104, y: 134, size: 74),
        Placement(business: 1, x: 26, y: 122, size: 80),
        Placement(business: 0, x: 88, y: 176, size: 38),
        Placement(business: 2, x: 174, y: 176, size: 46),
        Placement(business: 3, x: 168, y: 96, size: 46, bobs: true),
        Placement(business: 4, x: 248, y: 42, size: 72, bobs: true, bobDelay: 2),
        Placement(business: 6, x: 268, y: 122, size: 50, bobs: true, bobDelay: 1),
    ]

    private struct Bubble { let x, y, r, period, delay: Double }
    private static let bubbles: [Bubble] = [
        Bubble(x: 70, y: 250, r: 3, period: 7, delay: 0),
        Bubble(x: 78, y: 262, r: 2, period: 9, delay: 3),
        Bubble(x: 230, y: 255, r: 4, period: 8, delay: 5),
        Bubble(x: 300, y: 258, r: 2.5, period: 10, delay: 1),
        Bubble(x: 150, y: 260, r: 2, period: 11, delay: 7),
    ]

    private struct Fish { let y, length, period, delay: Double; let color: Color }
    private static let fish: [Fish] = [
        Fish(y: 70, length: 20, period: 22, delay: 0, color: Color(hex: 0xFF9B80)),
        Fish(y: 120, length: 16, period: 31, delay: 12, color: Color(hex: 0xFFE08A)),
    ]

    var body: some View {
        GeometryReader { geo in
            let w = Double(geo.size.width)
            let h = Double(geo.size.height)
            let s = max(w / 360, h / 240)
            let dx = (w - 360 * s) / 2
            let dy = h - 240 * s

            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    Image("SceneBackdrop")
                        .resizable()
                        .frame(width: 360 * s, height: 240 * s)
                        .offset(x: dx, y: dy)

                    Canvas { g, _ in
                        for f in Self.fish {
                            let p = ((t + f.delay) / f.period).truncatingRemainder(dividingBy: 1)
                            let x = -60 + p * 500
                            drawFish(g, x: dx + x * s, y: dy + f.y * s, length: f.length * s, color: f.color)
                        }
                    }

                    ForEach(Self.placements) { item in
                        let bob: Double = item.bobs && !reduceMotion ? -3 + 3 * cos(Double.pi * (t + item.bobDelay) / 4) : 0
                        let isOpen = owned[item.business] > 0
                        Image(Balance.businesses[item.business].spriteName)
                            .resizable()
                            .frame(width: item.size * s, height: item.size * s)
                            .opacity(isOpen ? 1 : 0.13)
                            .animation(.easeInOut(duration: 0.6), value: isOpen)
                            .offset(x: dx + item.x * s, y: dy + (item.y + bob) * s)
                    }

                    Canvas { g, _ in
                        for b in Self.bubbles {
                            let p = ((t + b.delay) / b.period).truncatingRemainder(dividingBy: 1)
                            let y = b.y - p * 270
                            let rect = CGRect(x: dx + (b.x - b.r) * s, y: dy + (y - b.r) * s,
                                              width: 2 * b.r * s, height: 2 * b.r * s)
                            g.stroke(Path(ellipseIn: rect), with: .color(Color(hex: 0xD8FBFF).opacity(0.55)),
                                     lineWidth: 1.2 * s)
                        }
                    }
                }
                .frame(width: w, height: h, alignment: .topLeading)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private func drawFish(_ g: GraphicsContext, x: Double, y: Double, length: Double, color: Color) {
        var body = Path()
        body.move(to: CGPoint(x: x, y: y))
        body.addQuadCurve(to: CGPoint(x: x + length, y: y), control: CGPoint(x: x + length / 2, y: y - length * 0.5))
        body.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: x + length / 2, y: y + length * 0.5))
        var tail = Path()
        tail.move(to: CGPoint(x: x, y: y))
        tail.addLine(to: CGPoint(x: x - length * 0.3, y: y - length * 0.3))
        tail.addLine(to: CGPoint(x: x - length * 0.3, y: y + length * 0.3))
        tail.closeSubpath()
        g.fill(body, with: .color(color))
        g.fill(tail, with: .color(color))
    }
}
