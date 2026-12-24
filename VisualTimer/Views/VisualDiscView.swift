import SwiftUI

struct CountdownWedgeShape: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let clamped = min(max(progress, 0), 1)
        var path = Path()
        guard clamped > 0 else { return path }

        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2

        if clamped >= 0.9999 {
            path.addEllipse(in: CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            return path
        }

        let startAngle = Angle.degrees(-90)
        let endAngle = Angle.degrees(-90 + 360 * clamped)

        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct VisualDiscView: View {
    let progress: Double
    let style: TimerStyle
    var showTicks: Bool = true

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: side / 2, y: side / 2)
            let outerRadius = side * 0.48
            let wedgeRadius = side * 0.40
            let hubRadius = side * 0.055

            ZStack {
                Circle()
                    .fill(Color(uiColor: .secondarySystemBackground))
                    .frame(width: outerRadius * 2, height: outerRadius * 2)
                    .overlay(
                        Circle()
                            .strokeBorder(style.accentColor.opacity(0.22), lineWidth: max(2, side * 0.008))
                    )

                Circle()
                    .fill(style.trackColor)
                    .frame(width: wedgeRadius * 2, height: wedgeRadius * 2)

                if showTicks {
                    Canvas { context, size in
                        let c = CGPoint(x: size.width / 2, y: size.height / 2)
                        let rOuter = min(size.width, size.height) * 0.465
                        for index in 0..<12 {
                            let isMajor = (index % 3 == 0)
                            let rInner = rOuter - (isMajor ? side * 0.032 : side * 0.020)
                            let radians = Double(index * 30 - 90) * .pi / 180.0
                            let p1 = CGPoint(
                                x: c.x + rInner * cos(radians),
                                y: c.y + rInner * sin(radians)
                            )
                            let p2 = CGPoint(
                                x: c.x + rOuter * cos(radians),
                                y: c.y + rOuter * sin(radians)
                            )
                            var tick = Path()
                            tick.move(to: p1)
                            tick.addLine(to: p2)
                            context.stroke(
                                tick,
                                with: .color(Color.secondary.opacity(isMajor ? 0.55 : 0.30)),
                                style: StrokeStyle(lineWidth: isMajor ? 2.5 : 1.5, lineCap: .round)
                            )
                        }
                    }
                    .frame(width: side, height: side)
                }

                CountdownWedgeShape(progress: progress)
                    .fill(style.accentColor)
                    .frame(width: wedgeRadius * 2, height: wedgeRadius * 2)

                Circle()
                    .fill(Color(uiColor: .systemBackground))
                    .frame(width: hubRadius * 2, height: hubRadius * 2)
                    .overlay(
                        Circle()
                            .strokeBorder(style.accentColor, lineWidth: max(2, side * 0.01))
                    )
            }
            .position(center)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
