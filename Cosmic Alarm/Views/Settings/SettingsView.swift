//
//  SettingsView.swift
//  Cosmic Alarm
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var showPartnerSettings = false
    @State private var showConnectPartner = false
    @State private var showAudioLibrary = false
    @State private var showArchive = false
    @State private var showNotifications = false
    @State private var showUploadCosmos = false
    @State private var showSignOutConfirm = false

    private var unreadNotificationCount: Int {
        let lastViewed = appState.currentUser?.settings.lastNotificationViewedAt ?? Date.distantPast
        return appState.notifications.filter { $0.createdAt > lastViewed }.count
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 32) {
                    // Profile section
                    profileSection

                    // Connection section
                    connectionSection

                    // Experience section
                    experienceSection

                    // Sign out
                    signOutButton

                    // Version
                    Text("Version 1.0.4 (Cosmos)")
                        .font(CosmicTheme.Typography.caption())
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                        .padding(.top, 8)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showPartnerSettings) {
            PartnerSettingsView()
        }
        .sheet(isPresented: $showConnectPartner) {
            ConnectPartnerView()
        }
        .sheet(isPresented: $showAudioLibrary) {
            AudioLibraryView()
        }
        .sheet(isPresented: $showArchive) {
            ArchiveView()
        }
        .sheet(isPresented: $showNotifications) {
            NotificationsView()
        }
        .sheet(isPresented: $showUploadCosmos) {
            UploadCosmosView()
        }
        .alert("Sign Out", isPresented: $showSignOutConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Sign Out", role: .destructive) {
                appState.signOut()
                dismiss()
            }
        } message: {
            Text("Are you sure you want to sign out?")
        }
    }

    private var profileSection: some View {
        VStack(spacing: 16) {
            // Profile image
            ProfileImageView(url: appState.currentUser?.profileImageUrl, size: 100)

            // Name
            Text(appState.currentUser?.displayName ?? "User")
                .font(CosmicTheme.Typography.heading(24))
                .foregroundColor(CosmicTheme.Colors.textPrimary)

            // Partner badge or connect button
            if appState.coupling?.status == .active, let partner = appState.partner {
                HStack(spacing: 8) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 12))
                    Text("Linked with \(partner.displayName)")
                        .font(CosmicTheme.Typography.body(14))
                }
                .foregroundColor(CosmicTheme.Colors.accent)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(CosmicTheme.Colors.accent.opacity(0.2))
                .cornerRadius(CosmicTheme.CornerRadius.full)
            } else if appState.coupling?.status == .pending {
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                        .font(.system(size: 12))
                    Text("Invitation Pending")
                        .font(CosmicTheme.Typography.body(14))
                }
                .foregroundColor(CosmicTheme.Colors.starYellow)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(CosmicTheme.Colors.starYellow.opacity(0.2))
                .cornerRadius(CosmicTheme.CornerRadius.full)
            } else {
                Button {
                    showConnectPartner = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .medium))
                        Text("Connect Partner")
                            .font(CosmicTheme.Typography.bodyMedium(14))
                    }
                    .foregroundColor(CosmicTheme.Colors.textPrimary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(CosmicTheme.Colors.cardBackgroundLight)
                    .cornerRadius(CosmicTheme.CornerRadius.full)
                }
            }
        }
    }

    private var connectionSection: some View {
        SettingsSection("CONNECTION") {
            // Partner settings - only show if actively coupled
            if appState.coupling?.status == .active {
                SettingsRow(
                    icon: "person.2.fill",
                    iconColor: CosmicTheme.Colors.purple,
                    title: "Partner Settings"
                ) {
                    showPartnerSettings = true
                }
            } else if appState.coupling?.status == .pending && appState.coupling?.initiatedBy == appState.currentUser?.id {
                // User sent an invitation that's pending
                SettingsRow(
                    icon: "person.2.fill",
                    iconColor: CosmicTheme.Colors.starYellow,
                    title: "Invitation Pending",
                    subtitle: "Waiting for \(appState.coupling?.inviteeEmail ?? "partner") to accept"
                ) {
                    showConnectPartner = true
                }
            } else {
                // No coupling or can connect
                SettingsRow(
                    icon: "person.2.fill",
                    iconColor: CosmicTheme.Colors.purple,
                    title: "Connect Partner"
                ) {
                    showConnectPartner = true
                }
            }

            Divider()
                .background(CosmicTheme.Colors.cardBackgroundLight)
                .padding(.leading, 76)

            // Renew Cosmos - available for everyone
            SettingsRow(
                icon: "arrow.up.circle.fill",
                iconColor: CosmicTheme.Colors.accent,
                title: "Renew Cosmos",
                subtitle: "Upload a new cosmos image"
            ) {
                showUploadCosmos = true
            }
        }
    }

    private var experienceSection: some View {
        SettingsSection("EXPERIENCE") {
            SettingsRow(
                icon: "waveform",
                iconColor: CosmicTheme.Colors.accent,
                title: "Audio Assets"
            ) {
                showAudioLibrary = true
            }

            Divider()
                .background(CosmicTheme.Colors.cardBackgroundLight)
                .padding(.leading, 76)

            SettingsRow(
                icon: "sparkles",
                iconColor: .cyan,
                title: "Cosmos Archive"
            ) {
                showArchive = true
            }

            Divider()
                .background(CosmicTheme.Colors.cardBackgroundLight)
                .padding(.leading, 76)

            SettingsRow(
                icon: "bell.fill",
                iconColor: CosmicTheme.Colors.starYellow,
                title: "Notifications",
                badgeCount: unreadNotificationCount
            ) {
                showNotifications = true
            }
        }
    }

    private var signOutButton: some View {
        Button {
            showSignOutConfirm = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 16))
                Text("Sign Out")
                    .font(CosmicTheme.Typography.bodyMedium())
            }
            .foregroundColor(CosmicTheme.Colors.textSecondary)
        }
        .padding(.top, 16)
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppState())
}
