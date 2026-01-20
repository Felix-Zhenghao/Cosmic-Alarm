//
//  AudioLibraryView.swift
//  Cosmic Alarm
//

import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

struct AudioLibraryView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @State private var localAssets: [LocalAudioAsset] = []
    @State private var selectedAssetId: String?
    @State private var playingAssetId: String?
    @State private var isLoading = false
    @State private var showDocumentPicker = false
    @State private var audioPlayer: AVAudioPlayer?

    private let localAudioManager = LocalAudioManager.shared

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Upload button
                    uploadButton

                    // My Sounds section (local)
                    if !localAssets.isEmpty {
                        localSoundsSection
                    }

                    // Empty state when no sounds
                    if localAssets.isEmpty {
                        emptyStateView
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
            .background(CosmicTheme.Colors.background.ignoresSafeArea())
            .navigationTitle("Audio Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        stopPlayback()
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundColor(CosmicTheme.Colors.textSecondary)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            loadAudioAssets()
            selectedAssetId = appState.currentUser?.settings.selectedSoundId
            // Auto-select if only one sound exists
            autoSelectIfNeeded()
        }
        .onDisappear {
            stopPlayback()
        }
        .sheet(isPresented: $showDocumentPicker) {
            DocumentPicker(onPick: handleFilePicked)
        }
    }

    private var uploadButton: some View {
        Button {
            showDocumentPicker = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                Text("Upload New Sound")
                    .font(CosmicTheme.Typography.bodyMedium())
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                LinearGradient(
                    colors: [CosmicTheme.Colors.accent, CosmicTheme.Colors.purple],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(CosmicTheme.CornerRadius.large)
        }
    }

    private var localSoundsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "music.note")
                    .font(.system(size: 14))
                    .foregroundColor(CosmicTheme.Colors.accent)

                Text("My Sounds")
                    .font(CosmicTheme.Typography.bodyMedium())
                    .foregroundColor(CosmicTheme.Colors.textPrimary)
            }

            VStack(spacing: 0) {
                ForEach(localAssets) { asset in
                    LocalAudioAssetRow(
                        asset: asset,
                        isSelected: selectedAssetId == "local_\(asset.id)",
                        isPlaying: playingAssetId == asset.id,
                        canShare: appState.coupling?.status == .active,
                        onPlay: { toggleLocalPlayback(asset) },
                        onSelect: { selectLocalAsset(asset) },
                        onShare: { shareAsset(asset) },
                        onDelete: { deleteLocalAsset(asset) }
                    )

                    if asset.id != localAssets.last?.id {
                        Divider()
                            .background(CosmicTheme.Colors.cardBackgroundLight)
                            .padding(.leading, 60)
                    }
                }
            }
            .background(CosmicTheme.Colors.cardBackground)
            .cornerRadius(CosmicTheme.CornerRadius.large)
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "music.note")
                .font(.system(size: 48))
                .foregroundColor(CosmicTheme.Colors.textMuted)

            Text("No Sounds Yet")
                .font(CosmicTheme.Typography.bodyMedium())
                .foregroundColor(CosmicTheme.Colors.textSecondary)

            Text("Upload your first alarm sound to get started")
                .font(CosmicTheme.Typography.caption())
                .foregroundColor(CosmicTheme.Colors.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Load Assets

    private func loadAudioAssets() {
        guard let userId = appState.currentUser?.id else { return }

        // Load local assets - includes both uploaded by user AND downloaded shared assets
        let allLocalAssets = localAudioManager.getLocalAssets(
            forUserId: userId,
            couplingId: appState.coupling?.id
        )

        // Remove duplicates by name - keep the most recent one
        var seenNames = Set<String>()
        localAssets = allLocalAssets
            .sorted { $0.createdAt > $1.createdAt }  // Sort by newest first
            .filter { asset in
                let normalizedName = asset.name.lowercased().trimmingCharacters(in: .whitespaces)
                if seenNames.contains(normalizedName) {
                    return false
                }
                seenNames.insert(normalizedName)
                return true
            }
    }

    // MARK: - Auto Selection

    private func autoSelectIfNeeded() {
        // If only one sound exists, auto-select it
        if localAssets.count == 1, let onlyAsset = localAssets.first {
            selectLocalAsset(onlyAsset)
        }
    }

    // MARK: - Local Playback

    private func toggleLocalPlayback(_ asset: LocalAudioAsset) {
        if playingAssetId == asset.id {
            stopPlayback()
        } else {
            playLocalAsset(asset)
        }
    }

    private func playLocalAsset(_ asset: LocalAudioAsset) {
        stopPlayback()

        guard let url = localAudioManager.getLocalFileURL(fileName: asset.fileName) else { return }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.play()
            playingAssetId = asset.id
        } catch {
            print("Failed to play local audio: \(error)")
        }
    }

    private func selectLocalAsset(_ asset: LocalAudioAsset) {
        guard var settings = appState.currentUser?.settings,
              let userId = appState.currentUser?.id else { return }

        let soundId = "local_\(asset.id)"
        selectedAssetId = soundId
        settings.selectedSoundId = soundId

        Task {
            try? await appState.firestoreService.updateUserSettings(userId: userId, settings: settings)
        }
    }

    private func deleteLocalAsset(_ asset: LocalAudioAsset) {
        do {
            try localAudioManager.deleteLocalFile(id: asset.id)
            loadAudioAssets()
        } catch {
            print("Failed to delete local asset: \(error)")
        }
    }

    // MARK: - Sharing

    private func shareAsset(_ asset: LocalAudioAsset) {
        guard let couplingId = appState.coupling?.id,
              let userId = appState.currentUser?.id,
              let partnerId = appState.partner?.id,
              let fileURL = localAudioManager.getLocalFileURL(fileName: asset.fileName) else { return }

        Task {
            do {
                // Upload temporarily to cloud
                let result = try await appState.storageService.uploadAudioFile(fileURL, couplingId: couplingId)

                // Create shared asset record in Firestore
                let sharedAsset = SharedAudioAsset(
                    couplingId: couplingId,
                    uploadedByUserId: userId,
                    name: asset.name,
                    fileUrl: result.url,
                    duration: asset.duration,
                    createdAt: Date(),
                    downloadedByPartner: false
                )

                let sharedAssetId = try await appState.firestoreService.createSharedAudioAsset(sharedAsset)

                // Mark local asset as shared
                localAudioManager.markAsShared(assetId: asset.id, couplingId: couplingId)

                // Notify partner about the shared audio
                let notification = AppNotification(
                    recipientUserId: partnerId,
                    senderUserId: userId,
                    senderName: appState.currentUser?.displayName,
                    senderProfileImageUrl: appState.currentUser?.profileImageUrl,
                    type: .audioAssetShared,
                    title: "New Audio Shared",
                    body: "\(appState.currentUser?.displayName ?? "Your partner") shared \"\(asset.name)\" with you",
                    relatedEntityId: sharedAssetId
                )
                try await appState.firestoreService.createNotification(notification)

                loadAudioAssets()
            } catch {
                print("Failed to share asset: \(error)")
            }
        }
    }

    // MARK: - Common

    private func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingAssetId = nil
    }

    private func handleFilePicked(_ url: URL) {
        guard let userId = appState.currentUser?.id else { return }

        let fileName = url.deletingPathExtension().lastPathComponent

        Task {
            do {
                _ = try await localAudioManager.saveAudioFile(
                    from: url,
                    name: fileName,
                    userId: userId
                )
                loadAudioAssets()
            } catch {
                print("Failed to save audio: \(error)")
            }
        }
    }
}

// MARK: - Row Components

struct LocalAudioAssetRow: View {
    let asset: LocalAudioAsset
    let isSelected: Bool
    let isPlaying: Bool
    let canShare: Bool
    let onPlay: () -> Void
    let onSelect: () -> Void
    let onShare: () -> Void
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                // Play button
                Button(action: onPlay) {
                    Circle()
                        .fill(CosmicTheme.Colors.cardBackgroundLight)
                        .frame(width: 44, height: 44)
                        .overlay(
                            Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                                .font(.system(size: 16))
                                .foregroundColor(CosmicTheme.Colors.textPrimary)
                        )
                }

                // Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(asset.name)
                        .font(CosmicTheme.Typography.bodyMedium())
                        .foregroundColor(CosmicTheme.Colors.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    HStack(spacing: 2) {
                        ForEach(0..<20, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 1)
                                .fill(isPlaying ? CosmicTheme.Colors.accent : CosmicTheme.Colors.textMuted)
                                .frame(width: 3, height: CGFloat.random(in: 4...16))
                        }
                    }
                }
                .frame(minWidth: 120, alignment: .leading)

                Spacer()

                // Share button (if coupled)
                if canShare && !asset.isShared {
                    Button(action: onShare) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14))
                            .foregroundColor(CosmicTheme.Colors.accent)
                    }
                    .padding(.trailing, 8)
                }

                // Duration
                Text(asset.formattedDuration)
                    .font(CosmicTheme.Typography.caption())
                    .foregroundColor(CosmicTheme.Colors.textMuted)

                // Selection indicator
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(CosmicTheme.Colors.accent)
                }

                // Delete button
                Button {
                    showDeleteConfirm = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 14))
                        .foregroundColor(CosmicTheme.Colors.destructive.opacity(0.7))
                }
            }
            .padding(12)
        }
        .alert("Delete Sound?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive, action: onDelete)
        } message: {
            Text("This sound will be permanently deleted.")
        }
    }
}

struct DocumentPicker: UIViewControllerRepresentable {
    let onPick: (URL) -> Void

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types: [UTType] = [.mp3, .audio, .mpeg4Audio]
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onPick: onPick)
    }

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void

        init(onPick: @escaping (URL) -> Void) {
            self.onPick = onPick
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onPick(url)
        }
    }
}

#Preview {
    AudioLibraryView()
        .environmentObject(AppState())
}
