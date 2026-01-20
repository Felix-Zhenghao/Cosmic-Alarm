//
//  Theme.swift
//  Cosmic Alarm
//

import SwiftUI

struct CosmicTheme {
    // MARK: - Colors
    struct Colors {
        static let background = Color(hex: "0D0D1A")
        static let cardBackground = Color(hex: "1A1A2E")
        static let cardBackgroundLight = Color(hex: "252542")
        static let accent = Color(hex: "FF6B8A")
        static let accentGradientStart = Color(hex: "FF6B8A")
        static let accentGradientEnd = Color(hex: "FF8E53")
        static let purple = Color(hex: "7B68EE")
        static let purpleLight = Color(hex: "9D8DF1")
        static let textPrimary = Color.white
        static let textSecondary = Color(hex: "8E8E9A")
        static let textMuted = Color(hex: "6B6B7B")
        static let destructive = Color(hex: "FF4757")
        static let success = Color(hex: "2ED573")
        static let warning = Color(hex: "FFA502")
        static let starYellow = Color(hex: "FFD93D")

        static var accentGradient: LinearGradient {
            LinearGradient(
                colors: [accentGradientStart, accentGradientEnd],
                startPoint: .leading,
                endPoint: .trailing
            )
        }

        static var backgroundGradient: LinearGradient {
            LinearGradient(
                colors: [Color(hex: "0D0D1A"), Color(hex: "1A1A2E")],
                startPoint: .top,
                endPoint: .bottom
            )
        }

        static var portholeGradient: RadialGradient {
            RadialGradient(
                colors: [.clear, Color.black.opacity(0.8), Color.black],
                center: .center,
                startRadius: 100,
                endRadius: 250
            )
        }
    }

    // MARK: - Typography
    struct Typography {
        static func title(_ size: CGFloat = 32) -> Font {
            .custom("Georgia", size: size)
        }

        static func titleItalic(_ size: CGFloat = 32) -> Font {
            .custom("Georgia-Italic", size: size)
        }

        static func heading(_ size: CGFloat = 24) -> Font {
            .system(size: size, weight: .semibold, design: .default)
        }

        static func body(_ size: CGFloat = 16) -> Font {
            .system(size: size, weight: .regular, design: .default)
        }

        static func bodyMedium(_ size: CGFloat = 16) -> Font {
            .system(size: size, weight: .medium, design: .default)
        }

        static func caption(_ size: CGFloat = 12) -> Font {
            .system(size: size, weight: .regular, design: .default)
        }

        static func label(_ size: CGFloat = 10) -> Font {
            .system(size: size, weight: .semibold, design: .default)
        }

        static func time(_ size: CGFloat = 72) -> Font {
            .system(size: size, weight: .light, design: .default)
        }
    }

    // MARK: - Spacing
    struct Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    // MARK: - Corner Radius
    struct CornerRadius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let extraLarge: CGFloat = 24
        static let full: CGFloat = 9999
    }

    // MARK: - Animation
    struct Animation {
        static let standard = SwiftUI.Animation.easeOut(duration: 0.35)
        static let spring = SwiftUI.Animation.spring(response: 0.4, dampingFraction: 0.8)
        static let slow = SwiftUI.Animation.easeInOut(duration: 0.6)
    }
}

// MARK: - Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - View Extensions
extension View {
    func cosmicBackground() -> some View {
        self.background(CosmicTheme.Colors.backgroundGradient.ignoresSafeArea())
    }

    func cardStyle() -> some View {
        self
            .background(CosmicTheme.Colors.cardBackground)
            .cornerRadius(CosmicTheme.CornerRadius.large)
    }

    func accentButtonStyle() -> some View {
        self
            .font(CosmicTheme.Typography.bodyMedium())
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(CosmicTheme.Colors.accentGradient)
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
    }

    func secondaryButtonStyle() -> some View {
        self
            .font(CosmicTheme.Typography.bodyMedium())
            .foregroundColor(CosmicTheme.Colors.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(CosmicTheme.Colors.cardBackgroundLight)
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
    }
}
