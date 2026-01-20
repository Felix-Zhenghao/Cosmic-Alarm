//
//  NotificationsView.swift
//  Cosmic Alarm
//

import SwiftUI

struct NotificationsView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Pending actions (includes accepted/declined to show status)
                    if !actionableNotifications.isEmpty {
                        notificationSection("PENDING ACTIONS", notifications: actionableNotifications, showActions: true)
                    }

                    // Today
                    if !todayNotifications.isEmpty {
                        notificationSection("TODAY", notifications: todayNotifications, showActions: false)
                    }

                    // Recent activity
                    if !recentNotifications.isEmpty {
                        notificationSection("RECENT ACTIVITY", notifications: recentNotifications, showActions: false)
                    }

                    // Empty state
                    if appState.notifications.isEmpty {
                        emptyState
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Notifications")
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
            .onAppear {
                Task {
                    await appState.markNotificationsAsViewed()
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var actionableNotifications: [AppNotification] {
        appState.notifications.filter {
            ($0.type == .partnershipRequest || $0.type == .curatorRole || $0.type == .audioAssetShared) &&
            $0.actionStatus == .pending
        }
    }

    private var todayNotifications: [AppNotification] {
        let calendar = Calendar.current
        return appState.notifications.filter {
            calendar.isDateInToday($0.createdAt) &&
            $0.type != .partnershipRequest &&
            $0.type != .curatorRole &&
            $0.type != .audioAssetShared
        }
    }

    private var recentNotifications: [AppNotification] {
        let calendar = Calendar.current
        return appState.notifications.filter {
            !calendar.isDateInToday($0.createdAt) &&
            $0.type != .partnershipRequest &&
            $0.type != .curatorRole &&
            $0.type != .audioAssetShared
        }
    }

    private func notificationSection(_ title: String, notifications: [AppNotification], showActions: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(CosmicTheme.Typography.label())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .tracking(1.5)

            VStack(spacing: 0) {
                ForEach(notifications) { notification in
                    NotificationRow(notification: notification, showActions: showActions)

                    if notification.id != notifications.last?.id {
                        Divider()
                            .background(CosmicTheme.Colors.cardBackgroundLight)
                    }
                }
            }
            .background(CosmicTheme.Colors.cardBackground)
            .cornerRadius(CosmicTheme.CornerRadius.large)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "bell.slash")
                .font(.system(size: 48))
                .foregroundColor(CosmicTheme.Colors.textMuted)

            Text("No notifications yet")
                .font(CosmicTheme.Typography.body())
                .foregroundColor(CosmicTheme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

struct NotificationRow: View {
    @EnvironmentObject var appState: AppState
    let notification: AppNotification
    let showActions: Bool

    @State private var isProcessing = false

    private let localAudioManager = LocalAudioManager.shared

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // Icon or profile image
            notificationIcon

            VStack(alignment: .leading, spacing: 4) {
                // Title
                HStack {
                    Text(notification.senderName ?? notification.title)
                        .font(CosmicTheme.Typography.bodyMedium())
                        .foregroundColor(CosmicTheme.Colors.textPrimary)

                    Spacer()

                    Text(notification.timeAgo)
                        .font(CosmicTheme.Typography.caption())
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                }

                // Body
                Text(notification.body)
                    .font(CosmicTheme.Typography.body(14))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .lineLimit(2)

                // Action buttons or status text
                if showActions {
                    actionContent
                        .padding(.top, 8)
                }
            }
        }
        .padding(16)
    }

    @ViewBuilder
    private var actionContent: some View {
        if notification.type == .audioAssetShared {
            downloadButton
        } else {
            actionButtons
        }
    }

    @ViewBuilder
    private var downloadButton: some View {
        Button {
            handleDownloadAudio()
        } label: {
            HStack(spacing: 6) {
                if isProcessing {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.8)
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                }
                Text("Download")
            }
            .font(CosmicTheme.Typography.bodyMedium(14))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .background(isProcessing ? CosmicTheme.Colors.accent.opacity(0.5) : CosmicTheme.Colors.accent)
            .cornerRadius(CosmicTheme.CornerRadius.medium)
        }
        .disabled(isProcessing)
    }

    @ViewBuilder
    private var notificationIcon: some View {
        switch notification.type {
        case .partnershipRequest:
            Circle()
                .fill(CosmicTheme.Colors.accent.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "heart.fill")
                        .foregroundColor(CosmicTheme.Colors.accent)
                )
        case .partnershipRequestAccepted:
            Circle()
                .fill(Color.green.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "heart.circle.fill")
                        .foregroundColor(.green)
                )
        case .partnershipRequestDeclined:
            Circle()
                .fill(CosmicTheme.Colors.textMuted.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "heart.slash.fill")
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                )
        case .curatorRole:
            Circle()
                .fill(CosmicTheme.Colors.purple.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "sparkles")
                        .foregroundColor(CosmicTheme.Colors.purple)
                )
        case .roleChangeAccepted:
            Circle()
                .fill(Color.green.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .foregroundColor(.green)
                )
        case .roleChangeDeclined:
            Circle()
                .fill(CosmicTheme.Colors.textMuted.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .foregroundColor(CosmicTheme.Colors.textMuted)
                )
        case .ritualResponse:
            ProfileImageView(url: notification.senderProfileImageUrl, size: 44)
        case .partnershipEnded:
            Circle()
                .fill(CosmicTheme.Colors.destructive.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "link.badge.plus")
                        .foregroundColor(CosmicTheme.Colors.destructive)
                )
        case .audioAssetShared:
            Circle()
                .fill(CosmicTheme.Colors.accent.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "waveform.circle.fill")
                        .foregroundColor(CosmicTheme.Colors.accent)
                )
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 12) {
            // Accept button
            Button {
                handleAccept()
            } label: {
                Text("Accept")
                    .font(CosmicTheme.Typography.bodyMedium(14))
                    .foregroundColor(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(isProcessing ? CosmicTheme.Colors.accent.opacity(0.5) : CosmicTheme.Colors.accent)
                    .cornerRadius(CosmicTheme.CornerRadius.medium)
            }
            .disabled(isProcessing)

            // Decline button
            Button {
                handleDecline()
            } label: {
                Text("Decline")
                    .font(CosmicTheme.Typography.bodyMedium(14))
                    .foregroundColor(CosmicTheme.Colors.textSecondary)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 8)
                    .background(isProcessing ? CosmicTheme.Colors.cardBackgroundLight.opacity(0.5) : CosmicTheme.Colors.cardBackgroundLight)
                    .cornerRadius(CosmicTheme.CornerRadius.medium)
            }
            .disabled(isProcessing)
        }
    }

    private func handleAccept() {
        guard !isProcessing else { return }
        isProcessing = true

        Task {
            guard let notificationId = notification.id,
                  let userId = appState.currentUser?.id else {
                isProcessing = false
                return
            }

            do {
                var completionMessage = ""

                switch notification.type {
                case .partnershipRequest:
                    if let couplingId = notification.relatedEntityId {
                        try await appState.acceptPartnerRequest(couplingId: couplingId)
                    }
                    completionMessage = "You accepted \(notification.senderName ?? "a")'s partnership invitation"
                case .curatorRole:
                    if let couplingId = notification.relatedEntityId {
                        try await appState.acceptRoleChange(couplingId: couplingId, notificationId: notificationId)
                    }
                    completionMessage = "You accepted \(notification.senderName ?? "a")'s role change request"
                default:
                    break
                }

                // Delete the original pending notification
                try await appState.firestoreService.deleteNotification(id: notificationId)

                // Create a new notification as a normal message
                if !completionMessage.isEmpty {
                    let completionNotification = AppNotification(
                        recipientUserId: userId,
                        senderUserId: notification.senderUserId,
                        senderName: notification.senderName,
                        senderProfileImageUrl: notification.senderProfileImageUrl,
                        type: .ritualResponse,
                        title: "Action Completed",
                        body: completionMessage,
                        isRead: true
                    )
                    try await appState.firestoreService.createNotification(completionNotification)
                }
            } catch {
                // Reset on error
                isProcessing = false
            }
        }
    }

    private func handleDecline() {
        guard !isProcessing else { return }
        isProcessing = true

        Task {
            guard let notificationId = notification.id,
                  let userId = appState.currentUser?.id else {
                isProcessing = false
                return
            }

            do {
                var completionMessage = ""

                switch notification.type {
                case .partnershipRequest:
                    if let couplingId = notification.relatedEntityId {
                        try await appState.declinePartnerRequest(couplingId: couplingId, notificationId: notificationId)
                    }
                    completionMessage = "You declined \(notification.senderName ?? "a")'s partnership invitation"
                case .curatorRole:
                    if let couplingId = notification.relatedEntityId {
                        try await appState.declineRoleChange(couplingId: couplingId, notificationId: notificationId)
                    }
                    completionMessage = "You declined \(notification.senderName ?? "a")'s role change request"
                default:
                    break
                }

                // Delete the original pending notification (if not already deleted by declinePartnerRequest)
                try? await appState.firestoreService.deleteNotification(id: notificationId)

                // Create a new notification as a normal message
                if !completionMessage.isEmpty {
                    let completionNotification = AppNotification(
                        recipientUserId: userId,
                        senderUserId: notification.senderUserId,
                        senderName: notification.senderName,
                        senderProfileImageUrl: notification.senderProfileImageUrl,
                        type: .ritualResponse,
                        title: "Action Completed",
                        body: completionMessage,
                        isRead: true
                    )
                    try await appState.firestoreService.createNotification(completionNotification)
                }
            } catch {
                // Reset on error
                isProcessing = false
            }
        }
    }

    private func handleDownloadAudio() {
        guard !isProcessing else { return }
        guard let sharedAssetId = notification.relatedEntityId,
              let notificationId = notification.id,
              let userId = appState.currentUser?.id else { return }

        isProcessing = true

        Task {
            do {
                // Fetch the shared audio asset from Firestore
                guard let sharedAsset = try await appState.firestoreService.getSharedAudioAsset(id: sharedAssetId),
                      let url = URL(string: sharedAsset.fileUrl) else {
                    isProcessing = false
                    return
                }

                // Download and save locally
                _ = try await localAudioManager.downloadAndSaveAudio(
                    from: url,
                    asset: sharedAsset,
                    userId: userId
                )

                // Mark as downloaded in Firestore
                try await appState.firestoreService.markSharedAudioAsDownloaded(id: sharedAssetId)

                // Delete from cloud storage (partner has downloaded it)
                try await appState.storageService.deleteFile(at: sharedAsset.fileUrl)

                // Delete the original pending notification
                try await appState.firestoreService.deleteNotification(id: notificationId)

                // Create a new notification as a normal message
                let completionNotification = AppNotification(
                    recipientUserId: userId,
                    senderUserId: notification.senderUserId,
                    senderName: notification.senderName,
                    senderProfileImageUrl: notification.senderProfileImageUrl,
                    type: .ritualResponse,
                    title: "Download Complete",
                    body: "You downloaded \"\(sharedAsset.name)\" from \(notification.senderName ?? "your partner")",
                    isRead: true
                )
                try await appState.firestoreService.createNotification(completionNotification)
            } catch {
                print("Failed to download audio: \(error)")
                isProcessing = false
            }
        }
    }
}

#Preview {
    NotificationsView()
        .environmentObject(AppState())
}
