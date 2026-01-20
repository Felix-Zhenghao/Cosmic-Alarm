//
//  PartnerSettingsView.swift
//  Cosmic Alarm
//

import SwiftUI

struct PartnerSettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var showChangeRole = false
    @State private var showEndPartnership = false

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 24) {
                SettingsSection("MANAGEMENT") {
                    // Change Role
                    SettingsRow(
                        icon: "arrow.left.arrow.right",
                        iconColor: CosmicTheme.Colors.purple,
                        title: "Change Role",
                        subtitle: roleChangeSubtitle
                    ) {
                        showChangeRole = true
                    }

                    Divider()
                        .background(CosmicTheme.Colors.cardBackgroundLight)
                        .padding(.leading, 76)

                    // End Partnership
                    SettingsRow(
                        icon: "link.badge.plus",
                        iconColor: CosmicTheme.Colors.destructive,
                        title: "End Partnership",
                        subtitle: "Shared archive will become read-only",
                        showChevron: false,
                        isDestructive: true
                    ) {
                        showEndPartnership = true
                    }
                }

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Partner Settings")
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
        .sheet(isPresented: $showChangeRole) {
            ChangeRoleView()
        }
        .sheet(isPresented: $showEndPartnership) {
            EndPartnershipView()
        }
    }

    private var roleChangeSubtitle: String {
        if appState.currentUser?.role == .maintainer {
            return "Switch from Maintainer to User"
        } else {
            return "Switch from User to Maintainer"
        }
    }
}

struct ChangeRoleView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var isLoading = false
    @State private var showSuccess = false

    private var isMaintainer: Bool {
        appState.currentUser?.role == .maintainer
    }

    var body: some View {
        NavigationView {
            VStack(spacing: 32) {
                // Role visualization
                roleVisualization
                    .padding(.top, 40)

                // Description
                Text(isMaintainer
                     ? "Switching to User will mean you receive the daily cosmos instead of sending it."
                     : "Switching to Maintainer will mean you curate and send the daily cosmos instead of receiving it.")
                    .font(CosmicTheme.Typography.body())
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Spacer()

                // Request button
                Button {
                    requestRoleChange()
                } label: {
                    HStack(spacing: 8) {
                        if isLoading {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(isMaintainer ? "Request to be User" : "Request to be Maintainer")
                                .font(CosmicTheme.Typography.bodyMedium())
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(CosmicTheme.Colors.accentGradient)
                    .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
                }
                .disabled(isLoading)
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Change Role")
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
        .alert("Request Sent!", isPresented: $showSuccess) {
            Button("OK") {
                dismiss()
            }
        } message: {
            Text("Your partner will be notified of your role change request.")
        }
    }

    private var roleVisualization: some View {
        HStack(spacing: 0) {
            // Current role
            VStack(spacing: 8) {
                Circle()
                    .fill(isMaintainer ? CosmicTheme.Colors.purple : CosmicTheme.Colors.purple.opacity(0.3))
                    .frame(width: 70, height: 70)
                    .overlay(
                        Image(systemName: isMaintainer ? "sparkles" : "moon.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    )

                Text(isMaintainer ? "MAINTAINER" : "USER")
                    .font(CosmicTheme.Typography.label())
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .tracking(1)
            }

            // Arrow
            VStack {
                Image(systemName: "arrow.right")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(CosmicTheme.Colors.textMuted)
                    .padding(.horizontal, 24)

                DashedLine()
                    .stroke(
                        CosmicTheme.Colors.textMuted,
                        style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                    )
                    .frame(width: 60, height: 1)
            }

            // Target role
            VStack(spacing: 8) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [CosmicTheme.Colors.accent, CosmicTheme.Colors.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 70, height: 70)
                    .overlay(
                        Image(systemName: isMaintainer ? "moon.fill" : "sparkles")
                            .font(.system(size: 28))
                            .foregroundColor(.white)
                    )

                Text(isMaintainer ? "USER" : "MAINTAINER")
                    .font(CosmicTheme.Typography.label())
                    .foregroundColor(CosmicTheme.Colors.accent)
                    .tracking(1)
            }
        }
    }

    private func requestRoleChange() {
        isLoading = true

        Task {
            do {
                try await appState.requestRoleChange()
                showSuccess = true
            } catch {
                // Handle error
            }
            isLoading = false
        }
    }
}

struct EndPartnershipView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var showEmailConfirm = false
    @State private var confirmEmail = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        ZStack {
            CosmicTheme.Colors.background
                .ignoresSafeArea()
                .opacity(0.95)

            VStack(spacing: 24) {
                Spacer()

                // Warning card
                VStack(spacing: 20) {
                    // Icon
                    Circle()
                        .fill(CosmicTheme.Colors.destructive.opacity(0.2))
                        .frame(width: 60, height: 60)
                        .overlay(
                            Image(systemName: "link.badge.plus")
                                .font(.system(size: 24))
                                .foregroundColor(CosmicTheme.Colors.destructive)
                                .rotationEffect(.degrees(45))
                        )

                    if !showEmailConfirm {
                        // First step
                        Text("End Partnership?")
                            .font(CosmicTheme.Typography.heading(24))
                            .foregroundColor(CosmicTheme.Colors.textPrimary)

                        Text("Your shared cosmic archive will become read-only. You will no longer receive daily images from \(appState.partner?.displayName ?? "your partner").")
                            .font(CosmicTheme.Typography.body())
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)

                        // End button
                        Button {
                            showEmailConfirm = true
                        } label: {
                            Text("End Partnership")
                                .font(CosmicTheme.Typography.bodyMedium())
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(CosmicTheme.Colors.destructive)
                                .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
                        }
                    } else {
                        // Email confirmation step
                        Text("Confirm with Account")
                            .font(CosmicTheme.Typography.heading(24))
                            .foregroundColor(CosmicTheme.Colors.textPrimary)

                        Text("To end your partnership, please type your Google account email below to confirm.")
                            .font(CosmicTheme.Typography.body())
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)

                        // Email input
                        TextField("your.email@gmail.com", text: $confirmEmail)
                            .font(CosmicTheme.Typography.body())
                            .foregroundColor(CosmicTheme.Colors.textPrimary)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .autocapitalization(.none)
                            .padding(16)
                            .background(CosmicTheme.Colors.cardBackgroundLight)
                            .cornerRadius(CosmicTheme.CornerRadius.large)

                        if let error = errorMessage {
                            Text(error)
                                .font(CosmicTheme.Typography.caption())
                                .foregroundColor(CosmicTheme.Colors.destructive)
                        }

                        // Confirm button
                        Button {
                            confirmEndPartnership()
                        } label: {
                            HStack {
                                if isLoading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("Confirm & End Partnership")
                                        .font(CosmicTheme.Typography.bodyMedium())
                                }
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(CosmicTheme.Colors.destructive)
                            .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
                        }
                        .disabled(confirmEmail.isEmpty || isLoading)
                    }

                    // Cancel button
                    Button {
                        if showEmailConfirm {
                            showEmailConfirm = false
                            confirmEmail = ""
                            errorMessage = nil
                        } else {
                            dismiss()
                        }
                    } label: {
                        Text("Cancel")
                            .font(CosmicTheme.Typography.body())
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
                .padding(24)
                .background(CosmicTheme.Colors.cardBackground)
                .cornerRadius(CosmicTheme.CornerRadius.extraLarge)
                .padding(.horizontal, 24)

                Spacer()
            }
        }
    }

    private func confirmEndPartnership() {
        isLoading = true
        errorMessage = nil

        Task {
            do {
                try await appState.endPartnership(confirmEmail: confirmEmail)
                dismiss()
            } catch let error as AppError {
                errorMessage = error.localizedDescription
            } catch {
                errorMessage = "Failed to end partnership. Please try again."
            }
            isLoading = false
        }
    }
}

#Preview {
    PartnerSettingsView()
        .environmentObject(AppState())
}
