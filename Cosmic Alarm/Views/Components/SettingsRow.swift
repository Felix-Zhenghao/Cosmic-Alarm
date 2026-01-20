//
//  SettingsRow.swift
//  Cosmic Alarm
//

import SwiftUI

struct SettingsRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String?
    let showChevron: Bool
    let isDestructive: Bool
    let badgeCount: Int
    let action: () -> Void

    init(
        icon: String,
        iconColor: Color = CosmicTheme.Colors.purple,
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        isDestructive: Bool = false,
        badgeCount: Int = 0,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
        self.showChevron = showChevron
        self.isDestructive = isDestructive
        self.badgeCount = badgeCount
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Icon with optional badge
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(iconColor.opacity(0.2))
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: icon)
                                .font(.system(size: 18, weight: .medium))
                                .foregroundColor(iconColor)
                        )

                    // Badge
                    if badgeCount > 0 {
                        Text(badgeCount > 99 ? "99+" : "\(badgeCount)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.red)
                            .clipShape(Capsule())
                            .offset(x: 6, y: -4)
                    }
                }

                // Title and subtitle
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(CosmicTheme.Typography.bodyMedium())
                        .foregroundColor(isDestructive ? CosmicTheme.Colors.destructive : CosmicTheme.Colors.textPrimary)

                    if let subtitle = subtitle {
                        Text(subtitle)
                            .font(CosmicTheme.Typography.caption())
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                // Chevron
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(CosmicTheme.Typography.label())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .tracking(1.5)
                .padding(.horizontal, 16)

            VStack(spacing: 0) {
                content
            }
            .background(CosmicTheme.Colors.cardBackground)
            .cornerRadius(CosmicTheme.CornerRadius.large)
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        SettingsSection("CONNECTION") {
            SettingsRow(
                icon: "person.2.fill",
                iconColor: CosmicTheme.Colors.purple,
                title: "Partner Settings",
                subtitle: nil
            ) {}
        }

        SettingsSection("EXPERIENCE") {
            SettingsRow(
                icon: "waveform",
                iconColor: CosmicTheme.Colors.accent,
                title: "Audio Assets"
            ) {}

            Divider()
                .background(CosmicTheme.Colors.cardBackgroundLight)
                .padding(.leading, 76)

            SettingsRow(
                icon: "sparkles",
                iconColor: .cyan,
                title: "Cosmos Archive"
            ) {}
        }
    }
    .padding()
    .cosmicBackground()
}
