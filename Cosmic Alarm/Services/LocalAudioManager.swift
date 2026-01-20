//
//  LocalAudioManager.swift
//  Cosmic Alarm
//

import Foundation
import AVFoundation
import FirebaseFirestore

class LocalAudioManager {
    static let shared = LocalAudioManager()

    private let fileManager = FileManager.default
    private let audioDirectory: URL
    private let metadataKey = "local_audio_assets"

    private init() {
        // Create audio directory in Documents
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        audioDirectory = documentsPath.appendingPathComponent("AudioAssets", isDirectory: true)

        // Create directory if it doesn't exist
        try? fileManager.createDirectory(at: audioDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Local File Storage

    /// Save an audio file locally from a picked URL
    func saveAudioFile(from sourceURL: URL, name: String, userId: String) async throws -> LocalAudioAsset {
        // Start accessing the security-scoped resource
        guard sourceURL.startAccessingSecurityScopedResource() else {
            throw LocalAudioError.accessDenied
        }
        defer { sourceURL.stopAccessingSecurityScopedResource() }

        // Generate unique filename
        let fileExtension = sourceURL.pathExtension
        let uniqueId = UUID().uuidString
        let fileName = "\(uniqueId).\(fileExtension)"
        let destinationURL = audioDirectory.appendingPathComponent(fileName)

        // Copy file to local storage
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        // Get duration
        let duration = try await getAudioDuration(from: destinationURL)

        // Create local asset metadata
        let asset = LocalAudioAsset(
            id: uniqueId,
            name: name,
            fileName: fileName,
            duration: duration,
            uploadedByUserId: userId,
            createdAt: Date(),
            isShared: false,
            sharedWithCouplingId: nil
        )

        // Save metadata
        var assets = getLocalAssets()
        assets.append(asset)
        saveLocalAssets(assets)

        return asset
    }

    /// Get URL for a local audio file
    func getLocalFileURL(fileName: String) -> URL? {
        let fileURL = audioDirectory.appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: fileURL.path) ? fileURL : nil
    }

    /// Delete a local audio file
    func deleteLocalFile(id: String) throws {
        var assets = getLocalAssets()
        guard let index = assets.firstIndex(where: { $0.id == id }) else { return }

        let asset = assets[index]
        let fileURL = audioDirectory.appendingPathComponent(asset.fileName)

        // Delete file
        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }

        // Remove from metadata
        assets.remove(at: index)
        saveLocalAssets(assets)
    }

    /// Get all local audio assets for a user
    func getLocalAssets(forUserId userId: String? = nil) -> [LocalAudioAsset] {
        let allAssets = getLocalAssets()
        if let userId = userId {
            return allAssets.filter { $0.uploadedByUserId == userId }
        }
        return allAssets
    }

    /// Get all local audio assets including shared ones for a coupling
    func getLocalAssets(forUserId userId: String, couplingId: String?) -> [LocalAudioAsset] {
        let allAssets = getLocalAssets()
        return allAssets.filter { asset in
            // Include if uploaded by user
            if asset.uploadedByUserId == userId { return true }
            // Include if shared with the user's coupling
            if let couplingId = couplingId, asset.sharedWithCouplingId == couplingId {
                return true
            }
            return false
        }
    }

    // MARK: - Sharing with Partner

    /// Mark an asset as shared with a coupling (for upload to cloud)
    func markAsShared(assetId: String, couplingId: String) {
        var assets = getLocalAssets()
        if let index = assets.firstIndex(where: { $0.id == assetId }) {
            assets[index].isShared = true
            assets[index].sharedWithCouplingId = couplingId
            saveLocalAssets(assets)
        }
    }

    /// Download a shared audio file from URL and save locally
    func downloadAndSaveAudio(from remoteURL: URL, asset: SharedAudioAsset, userId: String) async throws -> LocalAudioAsset {
        // Download file
        let (tempURL, _) = try await URLSession.shared.download(from: remoteURL)

        // Generate local filename
        let fileExtension = remoteURL.pathExtension.isEmpty ? "mp3" : remoteURL.pathExtension
        let uniqueId = UUID().uuidString
        let fileName = "\(uniqueId).\(fileExtension)"
        let destinationURL = audioDirectory.appendingPathComponent(fileName)

        // Move downloaded file to local storage
        try fileManager.moveItem(at: tempURL, to: destinationURL)

        // Create local asset
        let localAsset = LocalAudioAsset(
            id: uniqueId,
            name: asset.name,
            fileName: fileName,
            duration: asset.duration,
            uploadedByUserId: asset.uploadedByUserId,
            createdAt: Date(),
            isShared: true,
            sharedWithCouplingId: asset.couplingId,
            originalShareId: asset.id
        )

        // Save metadata
        var assets = getLocalAssets()
        assets.append(localAsset)
        saveLocalAssets(assets)

        return localAsset
    }

    /// Check if a shared asset is already downloaded
    func isAssetDownloaded(shareId: String) -> Bool {
        let assets = getLocalAssets()
        return assets.contains { $0.originalShareId == shareId }
    }

    /// Get the local asset for a shared asset
    func getLocalAsset(forShareId shareId: String) -> LocalAudioAsset? {
        let assets = getLocalAssets()
        return assets.first { $0.originalShareId == shareId }
    }

    // MARK: - Audio Duration

    private func getAudioDuration(from url: URL) async throws -> Int {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        return Int(CMTimeGetSeconds(duration))
    }

    // MARK: - Metadata Storage

    private func getLocalAssets() -> [LocalAudioAsset] {
        guard let data = UserDefaults.standard.data(forKey: metadataKey),
              let assets = try? JSONDecoder().decode([LocalAudioAsset].self, from: data) else {
            return []
        }
        return assets
    }

    private func saveLocalAssets(_ assets: [LocalAudioAsset]) {
        if let data = try? JSONEncoder().encode(assets) {
            UserDefaults.standard.set(data, forKey: metadataKey)
        }
    }
}

// MARK: - Local Audio Asset Model

struct LocalAudioAsset: Codable, Identifiable {
    var id: String
    var name: String
    var fileName: String
    var duration: Int
    var uploadedByUserId: String
    var createdAt: Date
    var isShared: Bool
    var sharedWithCouplingId: String?
    var originalShareId: String?  // ID of the shared asset this was downloaded from

    var formattedDuration: String {
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Shared Audio Asset (for Firestore)
// Note: This struct is used for sharing audio between partners via Firestore

struct SharedAudioAsset: Codable, Identifiable {
    @DocumentID var id: String?
    var couplingId: String
    var uploadedByUserId: String
    var name: String
    var fileUrl: String  // Temporary cloud URL
    var duration: Int
    var createdAt: Date
    var downloadedByPartner: Bool

    var formattedDuration: String {
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

// MARK: - Errors

enum LocalAudioError: LocalizedError {
    case accessDenied
    case fileNotFound
    case saveFailed
    case downloadFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Cannot access the audio file"
        case .fileNotFound:
            return "Audio file not found"
        case .saveFailed:
            return "Failed to save audio file"
        case .downloadFailed:
            return "Failed to download audio file"
        }
    }
}
