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
    @Environment(\.colorScheme) private var colorScheme

    let progress: Double
    let style: TimerStyle
    var showTicks: Bool = true
    var showNumerals: Bool = false

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let bezelRadius = side * 0.492
            let faceRadius = side * 0.478
            let wellRadius = side * (showNumerals ? 0.336 : 0.362)
            let hubRadius = side * 0.064
            let hubDotRadius = side * 0.028

            ZStack {
                // Machined outer bezel with soft elevation
                Circle()
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [Color(red: 0.25, green: 0.24, blue: 0.22), Color(red: 0.13, green: 0.12, blue: 0.11)]
                                : [Color.white, Color(red: 0.796, green: 0.776, blue: 0.741)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: bezelRadius * 2, height: bezelRadius * 2)
                    .shadow(
                        color: Color(red: 0.290, green: 0.267, blue: 0.235).opacity(isDark ? 0.45 : 0.22),
                        radius: side * 0.026,
                        x: 0,
                        y: side * 0.016
                    )

                // Warm stone dial face
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isDark
                                ? [Color(red: 0.18, green: 0.17, blue: 0.16), Color(red: 0.12, green: 0.115, blue: 0.11)]
                                : [Color(red: 0.973, green: 0.965, blue: 0.949), Color(red: 0.890, green: 0.875, blue: 0.847)],
                            center: UnitPoint(x: 0.5, y: 0.38),
                            startRadius: side * 0.04,
                            endRadius: side * 0.56
                        )
                    )
                    .frame(width: faceRadius * 2, height: faceRadius * 2)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.10) : Color(red: 0.780, green: 0.761, blue: 0.725),
                                lineWidth: 1
                            )
                    )

                // 60 crisp precision minute ticks + optional 0/15/30/45 numerals
                if showTicks {
                    Canvas { context, size in
                        let c = CGPoint(x: size.width / 2, y: size.height / 2)
                        let rOuter = min(size.width, size.height) * 0.466
                        let majorLen = side * 0.040
                        let minorLen = side * 0.020
                        let majorWidth = max(1.6, side * 0.0072)
                        let minorWidth = max(0.9, side * 0.0036)
                        let majorColor = isDark
                            ? Color.white.opacity(0.75)
                            : Color(red: 0.337, green: 0.322, blue: 0.298).opacity(0.95)
                        let minorColor = isDark
                            ? Color.white.opacity(0.32)
                            : Color(red: 0.541, green: 0.522, blue: 0.490).opacity(0.60)

                        for index in 0..<60 {
                            let isMajor = (index % 5 == 0)
                            let rInner = rOuter - (isMajor ? majorLen : minorLen)
                            let radians = (Double(index) * 6.0 - 90.0) * .pi / 180.0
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
                                with: .color(isMajor ? majorColor : minorColor),
                                style: StrokeStyle(lineWidth: isMajor ? majorWidth : minorWidth, lineCap: .round)
                            )
                        }
                    }
                    .frame(width: side, height: side)
                }

                if showNumerals {
                    let numRadius = side * 0.382
                    let numFontSize = max(10, side * 0.039)
                    let numColor = isDark
                        ? Color.white.opacity(0.68)
                        : Color(red: 0.420, green: 0.400, blue: 0.373)

                    ForEach([0, 15, 30, 45], id: \.self) { mark in
                        let radians = (Double(mark) * 6.0 - 90.0) * .pi / 180.0
                        Text("\(mark)")
                            .font(.system(size: numFontSize, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(numColor)
                            .offset(
                                x: numRadius * cos(radians),
                                y: numRadius * sin(radians)
                            )
                    }
                }

                // Recessed inner dial track well
                Circle()
                    .fill(style.trackColor)
                    .frame(width: wellRadius * 2, height: wellRadius * 2)
                    .overlay(
                        Circle()
                            .strokeBorder(Color.black.opacity(isDark ? 0.28 : 0.07), lineWidth: max(1.5, side * 0.010))
                    )

                // Countdown wedge with subtle diagonal depth
                CountdownWedgeShape(progress: progress)
                    .fill(
                        LinearGradient(
                            colors: [style.wedgeHighlightColor, style.wedgeDeepColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: wellRadius * 2, height: wellRadius * 2)

                // Crisp inner bevel highlight ring
                Circle()
                    .strokeBorder(Color.white.opacity(isDark ? 0.14 : 0.50), lineWidth: 1.2)
                    .frame(width: wellRadius * 2, height: wellRadius * 2)

                // Beveled machined center hub cap
                Circle()
                    .fill(
                        RadialGradient(
                            colors: isDark
                                ? [Color(red: 0.30, green: 0.29, blue: 0.27), Color(red: 0.16, green: 0.15, blue: 0.14)]
                                : [Color.white, Color(red: 0.835, green: 0.816, blue: 0.780)],
                            center: UnitPoint(x: 0.4, y: 0.35),
                            startRadius: 1,
                            endRadius: hubRadius * 1.4
                        )
                    )
                    .frame(width: hubRadius * 2, height: hubRadius * 2)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.18) : Color(red: 0.722, green: 0.698, blue: 0.659),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: Color.black.opacity(0.14), radius: 2, x: 0, y: 1)

                // Center accent pin
                Circle()
                    .fill(style.accentColor)
                    .frame(width: hubDotRadius * 2, height: hubDotRadius * 2)
            }
            .frame(width: side, height: side)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
