import SwiftUI
import UIKit

enum PrecisionTheme {
    private static func dynamic(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1.0)
        })
    }

    // Warm stone / porcelain grey Direction A palette
    static let background = dynamic(
        light: (0.925, 0.918, 0.898), // #ECEAE5
        dark:  (0.086, 0.082, 0.075)  // #161513
    )

    static let cardTop = dynamic(
        light: (0.980, 0.976, 0.965), // #FAF9F6
        dark:  (0.145, 0.137, 0.125)
    )

    static let cardBottom = dynamic(
        light: (0.957, 0.949, 0.929), // #F4F2ED
        dark:  (0.122, 0.114, 0.106)
    )

    static let cardSurface = dynamic(
        light: (0.969, 0.961, 0.945), // #F7F5F1
        dark:  (0.133, 0.125, 0.114)
    )

    static let cardBorder = dynamic(
        light: (0.855, 0.839, 0.808), // #DAD6CE
        dark:  (0.220, 0.208, 0.188)
    )

    static let fieldBackground = dynamic(
        light: (0.925, 0.914, 0.890), // #ECE9E3
        dark:  (0.098, 0.094, 0.086)
    )

    static let fieldBorder = dynamic(
        light: (0.851, 0.835, 0.804), // #D9D5CD
        dark:  (0.235, 0.220, 0.200)
    )

    static let primaryInk = dynamic(
        light: (0.137, 0.129, 0.118), // #23211E
        dark:  (0.953, 0.945, 0.929)
    )

    static let mutedInk = dynamic(
        light: (0.463, 0.443, 0.416), // #76716A
        dark:  (0.640, 0.616, 0.584)
    )

    static let secondaryButtonFill = dynamic(
        light: (0.894, 0.875, 0.847), // #E4DFD8
        dark:  (0.200, 0.188, 0.173)
    )

    static let holdStopBackground = dynamic(
        light: (0.965, 0.894, 0.878), // #F6E4E0
        dark:  (0.240, 0.125, 0.114)
    )

    static let holdStopBorder = dynamic(
        light: (0.922, 0.788, 0.757), // #EBC9C1
        dark:  (0.420, 0.200, 0.180)
    )

    static let holdStopForeground = dynamic(
        light: (0.784, 0.271, 0.184), // #C8452F
        dark:  (0.960, 0.490, 0.420)
    )

    static let hairline = dynamic(
        light: (0.839, 0.824, 0.792), // #D6D2CA
        dark:  (0.220, 0.208, 0.188)
    )

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [cardTop, cardBottom],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct PrecisionCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .background(
                PrecisionTheme.cardGradient,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(PrecisionTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.045), radius: 2, x: 0, y: 1)
    }
}

extension View {
    func precisionCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(PrecisionCardModifier(cornerRadius: cornerRadius))
    }

    func precisionSectionLabel() -> some View {
        self
            .font(.caption.weight(.bold))
            .textCase(.uppercase)
            .tracking(1.1)
            .foregroundStyle(PrecisionTheme.mutedInk)
    }
}
