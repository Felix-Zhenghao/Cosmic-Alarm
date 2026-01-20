//
//  LoginView.swift
//  Cosmic Alarm
//

import SwiftUI

struct LoginView: View {
    @EnvironmentObject var appState: AppState
    @State private var showAboutRitual = false

    var body: some View {
        ZStack {
            // Background
            backgroundView

            // Content
            VStack(spacing: 0) {
                Spacer()

                // Orbital animation
                orbitalView
                    .padding(.bottom, 60)

                // Title
                Text("Cosmic Alarm")
                    .font(CosmicTheme.Typography.title(36))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)
                    .padding(.bottom, 80)

                Spacer()

                // Sign in button
                signInButton
                    .padding(.horizontal, 32)
                    .padding(.bottom, 24)

                // Error message
                if let errorMessage = appState.errorMessage {
                    Text(errorMessage)
                        .font(CosmicTheme.Typography.body(14))
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .padding(.bottom, 16)
                }

                // About link
                Button {
                    showAboutRitual = true
                } label: {
                    Text("About the Ritual")
                        .font(CosmicTheme.Typography.body(14))
                        .foregroundColor(CosmicTheme.Colors.textSecondary)
                }
                .padding(.bottom, 48)
            }
        }
        .sheet(isPresented: $showAboutRitual) {
            AboutRitualView()
        }
        .onAppear {
            appState.errorMessage = nil
        }
    }

    private var backgroundView: some View {
        ZStack {
            CosmicTheme.Colors.background
                .ignoresSafeArea()

            // Stars
            GeometryReader { geometry in
                ForEach(0..<30, id: \.self) { _ in
                    Circle()
                        .fill(Color.white.opacity(Double.random(in: 0.1...0.5)))
                        .frame(width: CGFloat.random(in: 1...3))
                        .position(
                            x: CGFloat.random(in: 0...geometry.size.width),
                            y: CGFloat.random(in: 0...geometry.size.height)
                        )
                }
            }
        }
    }

    private var orbitalView: some View {
        ZStack {
            // Orbital path
            Path { path in
                path.move(to: CGPoint(x: 60, y: 120))
                path.addQuadCurve(
                    to: CGPoint(x: 180, y: 40),
                    control: CGPoint(x: 120, y: 60)
                )
            }
            .stroke(
                Color.white.opacity(0.3),
                style: StrokeStyle(lineWidth: 1, dash: [5, 5])
            )

            // Bottom orb (larger)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white, .white.opacity(0.8)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 20
                    )
                )
                .frame(width: 24, height: 24)
                .shadow(color: .white.opacity(0.5), radius: 10)
                .offset(x: -60, y: 50)

            // Top orb (smaller)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white, .white.opacity(0.8)],
                        center: .center,
                        startRadius: 0,
                        endRadius: 15
                    )
                )
                .frame(width: 18, height: 18)
                .shadow(color: .white.opacity(0.5), radius: 8)
                .offset(x: 60, y: -30)
        }
        .frame(width: 240, height: 160)
    }

    private var signInButton: some View {
        Button {
            Task {
                await appState.signInWithGoogle()
            }
        } label: {
            HStack(spacing: 12) {
                // Google logo
                Image(systemName: "g.circle.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.red)

                Text("Sign in with Google")
                    .font(CosmicTheme.Typography.bodyMedium())
                    .foregroundColor(.black)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Color.white)
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
        }
        .disabled(appState.isLoading)
        .opacity(appState.isLoading ? 0.7 : 1)
    }
}

struct AboutRitualView: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("The Ritual")
                        .font(CosmicTheme.Typography.title(28))
                        .foregroundColor(CosmicTheme.Colors.textPrimary)

                    Text("Cosmic Alarm transforms waking up into a moment of connection.")
                        .font(CosmicTheme.Typography.body())
                        .foregroundColor(CosmicTheme.Colors.textSecondary)

                    VStack(alignment: .leading, spacing: 16) {
                        ritualStep(
                            icon: "sparkles",
                            title: "The Maintainer",
                            description: "One partner curates daily cosmos images with personal messages."
                        )

                        ritualStep(
                            icon: "moon.stars.fill",
                            title: "The Awakening",
                            description: "Each morning, wake to a cosmos image personally chosen for you."
                        )

                        ritualStep(
                            icon: "heart.fill",
                            title: "The Response",
                            description: "Send a heart or message back to complete the daily ritual."
                        )

                        ritualStep(
                            icon: "archivebox.fill",
                            title: "The Archive",
                            description: "Build a shared history of cosmic moments together."
                        )
                    }

                    Spacer()
                }
                .padding(24)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundColor(CosmicTheme.Colors.accent)
                }
            }
        }
    }

    private func ritualStep(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 24))
                .foregroundColor(CosmicTheme.Colors.accent)
                .frame(width: 40)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(CosmicTheme.Typography.bodyMedium())
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text(description)
                    .font(CosmicTheme.Typography.body(14))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
            }
        }
    }
}

#Preview {
    LoginView()
        .environmentObject(AppState())
}
