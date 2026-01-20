//
//  AlarmingStateView.swift
//  Cosmic Alarm
//

import SwiftUI

struct AlarmingStateView: View {
    @EnvironmentObject var appState: AppState
    @State private var currentTime = Date()
    @State private var snoozeOffset: CGFloat = 0
    @State private var wakeOffset: CGFloat = 0
    @State private var imageScale: CGFloat = 1.0
    @State private var imageOffset: CGSize = .zero

    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Full-bleed cosmos image with Ken Burns effect
                cosmosImageView(size: geometry.size)

                // Gradient overlay for readability
                LinearGradient(
                    colors: [
                        .black.opacity(0.3),
                        .clear,
                        .clear,
                        .black.opacity(0.6)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                // Content
                VStack {
                    // Top: Current time
                    timeDisplay
                        .padding(.top, 80)

                    Spacer()

                    // Bottom: Snooze and Wake controls
                    controlsView
                        .padding(.bottom, 120)
                }
            }
        }
        .onReceive(timer) { _ in
            currentTime = Date()
        }
        .onAppear {
            startKenBurnsAnimation()
        }
    }

    private func cosmosImageView(size: CGSize) -> some View {
        // Use full screen bounds to avoid black bars
        let screenBounds = UIScreen.main.bounds

        return Group {
            if let entry = appState.currentCosmosEntry {
                AsyncImageView(url: entry.effectiveImageUrl)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: screenBounds.width, height: screenBounds.height)
                    .scaleEffect(imageScale)
                    .offset(imageOffset)
                    .clipped()
            } else {
                // Placeholder
                LinearGradient(
                    colors: [
                        Color(hex: "1a0a2e"),
                        Color(hex: "2d1b4e"),
                        Color(hex: "1a1a3e")
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .frame(width: screenBounds.width, height: screenBounds.height)
        .ignoresSafeArea()
    }

    private var timeDisplay: some View {
        VStack(spacing: 8) {
            Text(formatTime(currentTime))
                .font(CosmicTheme.Typography.time(80))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 2)

            // Curated by badge
            if let partner = appState.partner {
                HStack(spacing: 6) {
                    Circle()
                        .fill(CosmicTheme.Colors.accent)
                        .frame(width: 8, height: 8)

                    Text("Curated by \(partner.displayName)")
                        .font(CosmicTheme.Typography.body(14))
                        .foregroundColor(.white.opacity(0.9))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(CosmicTheme.Colors.accent.opacity(0.3))
                .cornerRadius(CosmicTheme.CornerRadius.full)
            }
        }
    }

    private var controlsView: some View {
        HStack(spacing: 0) {
            // Snooze control (left)
            snoozeControl
                .frame(maxWidth: .infinity)

            // Wake up control (right)
            wakeControl
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 24)
    }

    private var snoozeControl: some View {
        VStack(spacing: 8) {
            // Moon icon with slide indicator
            ZStack {
                Circle()
                    .fill(Color.black.opacity(0.4))
                    .frame(width: 70, height: 70)

                Image(systemName: "moon.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.white)
            }
            .offset(x: snoozeOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.width < 0 {
                            snoozeOffset = max(value.translation.width, -100)
                        }
                    }
                    .onEnded { value in
                        if value.translation.width < -80 {
                            appState.snoozeAlarm()
                        }
                        withAnimation(.spring()) {
                            snoozeOffset = 0
                        }
                    }
            )

            HStack(spacing: 4) {
                Text("SLIDE")
                    .font(CosmicTheme.Typography.label())
                    .foregroundColor(.white.opacity(0.7))
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.7))
            }

            Text("Snooze")
                .font(CosmicTheme.Typography.body(14))
                .foregroundColor(.white.opacity(0.9))
        }
    }

    private var wakeControl: some View {
        VStack(spacing: 8) {
            // Sun icon with slide indicator
            ZStack {
                Circle()
                    .fill(CosmicTheme.Colors.accent.opacity(0.8))
                    .frame(width: 70, height: 70)

                Image(systemName: "sun.max.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.white)
            }
            .offset(y: wakeOffset)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if value.translation.height < 0 {
                            wakeOffset = max(value.translation.height, -100)
                        }
                    }
                    .onEnded { value in
                        if value.translation.height < -80 {
                            appState.dismissAlarm()
                        }
                        withAnimation(.spring()) {
                            wakeOffset = 0
                        }
                    }
            )

            HStack(spacing: 4) {
                Text("RISE")
                    .font(CosmicTheme.Typography.label())
                    .foregroundColor(.white.opacity(0.7))
                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.7))
            }

            Text("Wake Up")
                .font(CosmicTheme.Typography.body(14))
                .foregroundColor(.white.opacity(0.9))
        }
    }

    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func startKenBurnsAnimation() {
        // Ken Burns effect - slow zoom and pan
        withAnimation(
            .easeInOut(duration: 30)
            .repeatForever(autoreverses: true)
        ) {
            imageScale = 1.1
            imageOffset = CGSize(width: 20, height: 20)
        }
    }
}

#Preview {
    AlarmingStateView()
        .environmentObject(AppState())
}
