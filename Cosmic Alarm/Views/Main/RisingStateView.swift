//
//  RisingStateView.swift
//  Cosmic Alarm
//

import SwiftUI

struct RisingStateView: View {
    @EnvironmentObject var appState: AppState
    @State private var showMessageInput = false
    @State private var heartAnimating = false
    @State private var cardOffset: CGFloat = 300

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                CosmicTheme.Colors.background
                    .ignoresSafeArea()

                // Main content with flexible image and bottom-anchored card
                VStack(spacing: 0) {
                    // Cosmos image (flexible height - fills available space)
                    cosmosImageView(width: geometry.size.width)

                    // Message card (fixed at bottom, height determined by content)
                    messageCard
                        .offset(y: cardOffset)
                }
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        // Only allow upward swipe (negative translation)
                        if value.translation.height < 0 {
                            cardOffset = value.translation.height
                        }
                    }
                    .onEnded { value in
                        // Trigger finish when swiped up enough
                        if value.translation.height < -100 {
                            appState.finishRising()
                        } else {
                            withAnimation(.spring()) {
                                cardOffset = 0
                            }
                        }
                    }
            )
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                cardOffset = 0
            }
        }
        .sheet(isPresented: $showMessageInput) {
            MessageInputView()
        }
    }

    private func cosmosImageView(width: CGFloat) -> some View {
        Group {
            if let entry = appState.currentCosmosEntry {
                AsyncImageView(url: entry.effectiveImageUrl)
                    .frame(width: width)
                    .frame(maxHeight: .infinity)
                    .clipped()
            } else {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "1a0a2e"), Color(hex: "2d1b4e")],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(maxHeight: .infinity)
            }
        }
        .ignoresSafeArea(edges: .top)
    }

    private var messageCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Description text
            if let entry = appState.currentCosmosEntry {
                Text(entry.description)
                    .font(CosmicTheme.Typography.body(18))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Signature
            if let partner = appState.partner {
                Text("- \(partner.displayName.uppercased())")
                    .font(CosmicTheme.Typography.label(12))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .tracking(2)
            }

            // Actions row
            HStack {
                // Heart button
                heartButton

                // Swipe indicator (centered)
                Spacer()
                swipeIndicator
                Spacer()

                // Leave message button
                Button {
                    showMessageInput = true
                } label: {
                    HStack(spacing: 6) {
                        Text("leave a msg...")
                            .font(CosmicTheme.Typography.body(14))
                            .foregroundColor(CosmicTheme.Colors.textSecondary)

                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(CosmicTheme.Colors.cardBackgroundLight)
                    .cornerRadius(CosmicTheme.CornerRadius.full)
                }
            }
            .padding(.top, 8)
        }
        .padding(24)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(
            CosmicTheme.Colors.background
                .cornerRadius(CosmicTheme.CornerRadius.extraLarge, corners: [.topLeft, .topRight])
        )
    }

    private var heartButton: some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                heartAnimating = true
            }

            Task {
                try? await appState.sendHeartResponse()
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                heartAnimating = false
            }
        } label: {
            Image(systemName: appState.hasHeartedCurrentCosmos ? "heart.fill" : "heart")
                .font(.system(size: 28))
                .foregroundColor(CosmicTheme.Colors.accent)
                .scaleEffect(heartAnimating ? 1.3 : 1.0)
        }
        .disabled(appState.hasHeartedCurrentCosmos)
    }

    private var swipeIndicator: some View {
        VStack(spacing: 4) {
            Image(systemName: "chevron.up")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(CosmicTheme.Colors.textMuted)

            Text("SWIPE TO CONTINUE")
                .font(CosmicTheme.Typography.caption())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .tracking(1)
        }
    }
}

// Extension for rounded corners on specific sides
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

struct MessageInputView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @FocusState private var isTextFieldFocused: Bool

    private let maxCharacters = 100

    var body: some View {
        ZStack {
            // Background
            CosmicTheme.Colors.background
                .ignoresSafeArea()

            // Dimmed cosmic background
            Image(systemName: "hurricane")
                .font(.system(size: 300))
                .foregroundColor(CosmicTheme.Colors.cardBackground)
                .rotationEffect(.degrees(45))
                .offset(y: 100)

            VStack {
                // Close button
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                            .frame(width: 44, height: 44)
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)

                Spacer()

                // Message display
                VStack(spacing: 24) {
                    Text(appState.draftRisingMessage.isEmpty ? "Type your message..." : appState.draftRisingMessage)
                        .font(CosmicTheme.Typography.title(24))
                        .foregroundColor(appState.draftRisingMessage.isEmpty ? CosmicTheme.Colors.textMuted : CosmicTheme.Colors.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .frame(minHeight: 100)

                    // Character count
                    Text("\(appState.draftRisingMessage.count)/\(maxCharacters)")
                        .font(CosmicTheme.Typography.caption())
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                }

                Spacer()

                // Hidden text field for input
                TextField("", text: $appState.draftRisingMessage)
                    .focused($isTextFieldFocused)
                    .opacity(0)
                    .frame(height: 0)
                    .onChange(of: appState.draftRisingMessage) { _, newValue in
                        if newValue.count > maxCharacters {
                            appState.draftRisingMessage = String(newValue.prefix(maxCharacters))
                        }
                    }

                // Send button
                HStack {
                    Spacer()
                    Button {
                        sendMessage()
                    } label: {
                        Circle()
                            .fill(CosmicTheme.Colors.accent)
                            .frame(width: 56, height: 56)
                            .overlay(
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(.white)
                            )
                    }
                    .disabled(appState.draftRisingMessage.isEmpty)
                    .opacity(appState.draftRisingMessage.isEmpty ? 0.5 : 1)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            isTextFieldFocused = true
        }
    }

    private func sendMessage() {
        Task {
            try? await appState.sendMessageResponse(message: appState.draftRisingMessage)
            dismiss()
            // Navigate back to main page after sending
            appState.finishRising()
        }
    }
}

#Preview {
    RisingStateView()
        .environmentObject(AppState())
}
