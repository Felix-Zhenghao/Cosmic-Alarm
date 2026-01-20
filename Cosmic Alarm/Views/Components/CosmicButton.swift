//
//  CosmicButton.swift
//  Cosmic Alarm
//

import SwiftUI

struct CosmicButton: View {
    let title: String
    let icon: String?
    let style: ButtonStyle
    let action: () -> Void

    enum ButtonStyle {
        case primary
        case secondary
        case destructive
        case google
    }

    init(
        _ title: String,
        icon: String? = nil,
        style: ButtonStyle = .primary,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let icon = icon {
                    if style == .google {
                        Image("google_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                    } else {
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .medium))
                    }
                }
                Text(title)
                    .font(CosmicTheme.Typography.bodyMedium())
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundColor(foregroundColor)
            .background(background)
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary, .destructive:
            return .white
        case .secondary:
            return CosmicTheme.Colors.textPrimary
        case .google:
            return .black
        }
    }

    @ViewBuilder
    private var background: some View {
        switch style {
        case .primary:
            CosmicTheme.Colors.accentGradient
        case .secondary:
            Color(CosmicTheme.Colors.cardBackgroundLight)
        case .destructive:
            Color(CosmicTheme.Colors.destructive)
        case .google:
            Color.white
        }
    }
}

struct CosmicIconButton: View {
    let icon: String
    let size: CGFloat
    let action: () -> Void

    init(_ icon: String, size: CGFloat = 44, action: @escaping () -> Void) {
        self.icon = icon
        self.size = size
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.45, weight: .medium))
                .foregroundColor(CosmicTheme.Colors.textPrimary)
                .frame(width: size, height: size)
                .background(CosmicTheme.Colors.cardBackground.opacity(0.8))
                .clipShape(Circle())
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        CosmicButton("Primary Button", icon: "arrow.right", style: .primary) {}
        CosmicButton("Secondary Button", style: .secondary) {}
        CosmicButton("Destructive", style: .destructive) {}
        CosmicButton("Sign in with Google", icon: "g.circle.fill", style: .google) {}
    }
    .padding()
    .cosmicBackground()
}
