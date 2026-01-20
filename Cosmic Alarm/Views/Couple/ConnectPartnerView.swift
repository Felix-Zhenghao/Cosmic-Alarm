//
//  ConnectPartnerView.swift
//  Cosmic Alarm
//

import SwiftUI

struct ConnectPartnerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var partnerEmail = ""
    @State private var selectedRole: UserRole = .maintainer
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showSuccess = false
    @State private var showCancelConfirm = false

    private var hasPendingInvitation: Bool {
        appState.coupling?.status == .pending && appState.coupling?.initiatedBy == appState.currentUser?.id
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 32) {
                    if hasPendingInvitation {
                        // Show pending invitation state
                        pendingInvitationView
                    } else {
                        // Show connect partner form
                        connectPartnerForm
                    }

                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle(hasPendingInvitation ? "Pending Invitation" : "Connect Partner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .alert("Invitation Sent!", isPresented: $showSuccess) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text("Your invitation has been sent to \(partnerEmail). They'll be notified to connect with you.")
        }
        .alert("Cancel Invitation?", isPresented: $showCancelConfirm) {
            Button("Keep Waiting", role: .cancel) {}
            Button("Cancel Invitation", role: .destructive) {
                cancelInvitation()
            }
        } message: {
            Text("This will cancel your pending invitation. You can send a new one afterwards.")
        }
    }

    private var pendingInvitationView: some View {
        VStack(spacing: 32) {
            // Waiting icon
            ZStack {
                Circle()
                    .fill(CosmicTheme.Colors.starYellow.opacity(0.2))
                    .frame(width: 100, height: 100)

                Image(systemName: "hourglass")
                    .font(.system(size: 40))
                    .foregroundColor(CosmicTheme.Colors.starYellow)
            }
            .padding(.top, 40)

            VStack(spacing: 12) {
                Text("Waiting for Response")
                    .font(CosmicTheme.Typography.heading(24))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text("You've sent an invitation to")
                    .font(CosmicTheme.Typography.body())
                    .foregroundColor(CosmicTheme.Colors.textSecondary)

                Text(appState.coupling?.inviteeEmail ?? "your partner")
                    .font(CosmicTheme.Typography.bodyMedium())
                    .foregroundColor(CosmicTheme.Colors.accent)

                Text("They need to accept the invitation to connect your orbits.")
                    .font(CosmicTheme.Typography.body(14))
                    .foregroundColor(CosmicTheme.Colors.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
            }

            // Cancel invitation button
            Button {
                showCancelConfirm = true
            } label: {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .tint(CosmicTheme.Colors.destructive)
                    } else {
                        Text("Cancel Invitation")
                            .font(CosmicTheme.Typography.bodyMedium())
                    }
                }
                .foregroundColor(CosmicTheme.Colors.destructive)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(CosmicTheme.Colors.destructive.opacity(0.15))
                .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
            }
            .disabled(isLoading)
            .padding(.top, 24)

            if let error = errorMessage {
                Text(error)
                    .font(CosmicTheme.Typography.body(14))
                    .foregroundColor(CosmicTheme.Colors.destructive)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var connectPartnerForm: some View {
        VStack(spacing: 32) {
            // Orbital visual
            orbitalVisual
                .padding(.top, 20)

            // Title and description
            VStack(spacing: 12) {
                Text("Link Your Orbits")
                    .font(CosmicTheme.Typography.heading(24))
                    .foregroundColor(CosmicTheme.Colors.textPrimary)

                Text("Connect with your partner to synchronize your cosmos. Choose your role in this orbit.")
                    .font(CosmicTheme.Typography.body())
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }

            // Role selector
            roleSelector

            // Role description
            roleDescription

            // Email input
            emailInput

            // Send invitation button
            sendButton
                .padding(.top, 8)

            // Error message
            if let error = errorMessage {
                Text(error)
                    .font(CosmicTheme.Typography.body(14))
                    .foregroundColor(CosmicTheme.Colors.destructive)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var orbitalVisual: some View {
        HStack(spacing: 0) {
            // Person icon
            Circle()
                .fill(CosmicTheme.Colors.cardBackground)
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: "person.fill")
                        .font(.system(size: 24))
                        .foregroundColor(CosmicTheme.Colors.textSecondary)
                )

            // Dashed line
            DashedLine()
                .stroke(
                    CosmicTheme.Colors.accent.opacity(0.5),
                    style: StrokeStyle(lineWidth: 2, dash: [6, 4])
                )
                .frame(width: 80, height: 2)

            // Heart icon
            Circle()
                .stroke(CosmicTheme.Colors.accent, style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                .frame(width: 60, height: 60)
                .overlay(
                    Image(systemName: "heart.fill")
                        .font(.system(size: 24))
                        .foregroundColor(CosmicTheme.Colors.accent)
                )
        }
    }

    private var roleSelector: some View {
        HStack(spacing: 0) {
            // Maintainer button
            Button {
                withAnimation {
                    selectedRole = .maintainer
                }
            } label: {
                Text("I am the Maintainer")
                    .font(CosmicTheme.Typography.bodyMedium(14))
                    .foregroundColor(selectedRole == .maintainer ? .white : CosmicTheme.Colors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        selectedRole == .maintainer
                            ? CosmicTheme.Colors.cardBackgroundLight
                            : Color.clear
                    )
                    .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
            }

            // User button
            Button {
                withAnimation {
                    selectedRole = .user
                }
            } label: {
                Text("I am the User")
                    .font(CosmicTheme.Typography.bodyMedium(14))
                    .foregroundColor(selectedRole == .user ? .white : CosmicTheme.Colors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        selectedRole == .user
                            ? CosmicTheme.Colors.cardBackgroundLight
                            : Color.clear
                    )
                    .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
            }
        }
        .background(CosmicTheme.Colors.cardBackground)
        .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
    }

    private var roleDescription: some View {
        Text(selectedRole == .maintainer
             ? "As the Maintainer, you curate the morning cosmos for your partner."
             : "As the User, you receive the daily cosmos from your partner.")
            .font(CosmicTheme.Typography.body(14))
            .foregroundColor(CosmicTheme.Colors.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
    }

    private var emailInput: some View {
        HStack(spacing: 12) {
            Image(systemName: "envelope.fill")
                .font(.system(size: 18))
                .foregroundColor(CosmicTheme.Colors.textMuted)

            TextField("Partner's Google Email", text: $partnerEmail)
                .font(CosmicTheme.Typography.body())
                .foregroundColor(CosmicTheme.Colors.textPrimary)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .autocapitalization(.none)
                .autocorrectionDisabled()
        }
        .padding(16)
        .background(CosmicTheme.Colors.cardBackground)
        .cornerRadius(CosmicTheme.CornerRadius.large)
    }

    private var sendButton: some View {
        Button {
            sendInvitation()
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text("Send Invitation")
                        .font(CosmicTheme.Typography.bodyMedium())
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 16))
                }
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(CosmicTheme.Colors.accentGradient)
            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
        }
        .disabled(partnerEmail.isEmpty || isLoading)
        .opacity(partnerEmail.isEmpty ? 0.6 : 1)
    }

    private func sendInvitation() {
        guard !partnerEmail.isEmpty else { return }
        guard partnerEmail != appState.currentUser?.email else {
            errorMessage = "You can't couple with yourself"
            return
        }

        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await appState.sendPartnerInvitation(
                    email: partnerEmail,
                    asMaintainer: selectedRole == .maintainer
                )
                showSuccess = true
            } catch let error as AppError {
                errorMessage = error.localizedDescription
            } catch {
                errorMessage = "Failed to send invitation. Please try again."
            }
            isLoading = false
        }
    }

    private func cancelInvitation() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await appState.cancelPendingInvitation()
                dismiss()
            } catch {
                errorMessage = "Failed to cancel invitation. Please try again."
            }
            isLoading = false
        }
    }
}

struct DashedLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.width, y: rect.midY))
        return path
    }
}

#Preview {
    ConnectPartnerView()
        .environmentObject(AppState())
}
