//
//  LocalImageManager.swift
//  Cosmic Alarm
//
//  Manages local image storage for cosmos images.
//  Images are stored locally first, and only uploaded to Firebase when shared with a partner.
//

import Foundation
import UIKit

class LocalImageManager {
    static let shared = LocalImageManager()

    private let fileManager = FileManager.default
    private let imageDirectory: URL
    private let metadataKey = "local_cosmos_images"

    private init() {
        // Create images directory in Documents
        let documentsPath = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        imageDirectory = documentsPath.appendingPathComponent("CosmosImages", isDirectory: true)

        // Create directory if it doesn't exist
        try? fileManager.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Local File Storage

    /// Save an image locally
    func saveImage(_ image: UIImage, userId: String) throws -> LocalCosmosImage {
        // Generate unique filename
        let uniqueId = UUID().uuidString
        let fileName = "\(uniqueId).jpg"
        let destinationURL = imageDirectory.appendingPathComponent(fileName)

        // Convert to JPEG and save
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw LocalImageError.saveFailed
        }

        try imageData.write(to: destinationURL)

        // Create local image metadata
        let localImage = LocalCosmosImage(
            id: uniqueId,
            fileName: fileName,
            uploadedByUserId: userId,
            createdAt: Date(),
            isShared: false,
            sharedWithCouplingId: nil
        )

        // Save metadata
        var images = getLocalImages()
        images.append(localImage)
        saveLocalImages(images)

        return localImage
    }

    /// Get URL for a local image file
    func getLocalFileURL(fileName: String) -> URL? {
        let fileURL = imageDirectory.appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: fileURL.path) ? fileURL : nil
    }

    /// Get UIImage from local file
    func getImage(fileName: String) -> UIImage? {
        guard let url = getLocalFileURL(fileName: fileName),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }

    /// Delete a local image file
    func deleteLocalImage(id: String) throws {
        var images = getLocalImages()
        guard let index = images.firstIndex(where: { $0.id == id }) else { return }

        let image = images[index]
        let fileURL = imageDirectory.appendingPathComponent(image.fileName)

        // Delete file
        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }

        // Remove from metadata
        images.remove(at: index)
        saveLocalImages(images)
    }

    /// Get all local images for a user
    func getLocalImages(forUserId userId: String? = nil) -> [LocalCosmosImage] {
        let allImages = getLocalImages()
        if let userId = userId {
            return allImages.filter { $0.uploadedByUserId == userId }
        }
        return allImages
    }

    /// Get a specific local image by ID
    func getLocalImage(id: String) -> LocalCosmosImage? {
        return getLocalImages().first { $0.id == id }
    }

    // MARK: - Sharing with Partner

    /// Mark an image as shared with a coupling
    func markAsShared(imageId: String, couplingId: String) {
        var images = getLocalImages()
        if let index = images.firstIndex(where: { $0.id == imageId }) {
            images[index].isShared = true
            images[index].sharedWithCouplingId = couplingId
            saveLocalImages(images)
        }
    }

    /// Download an image from URL and save locally
    func downloadAndSaveImage(from remoteURL: URL, userId: String, originalShareId: String? = nil) async throws -> LocalCosmosImage {
        // Download file
        let (data, _) = try await URLSession.shared.data(from: remoteURL)

        guard let image = UIImage(data: data) else {
            throw LocalImageError.downloadFailed
        }

        // Generate local filename
        let uniqueId = UUID().uuidString
        let fileName = "\(uniqueId).jpg"
        let destinationURL = imageDirectory.appendingPathComponent(fileName)

        // Save image
        guard let imageData = image.jpegData(compressionQuality: 0.9) else {
            throw LocalImageError.saveFailed
        }
        try imageData.write(to: destinationURL)

        // Create local image metadata
        let localImage = LocalCosmosImage(
            id: uniqueId,
            fileName: fileName,
            uploadedByUserId: userId,
            createdAt: Date(),
            isShared: true,
            sharedWithCouplingId: nil,
            originalShareId: originalShareId
        )

        // Save metadata
        var images = getLocalImages()
        images.append(localImage)
        saveLocalImages(images)

        return localImage
    }

    /// Check if a shared image is already downloaded
    func isImageDownloaded(shareId: String) -> Bool {
        let images = getLocalImages()
        return images.contains { $0.originalShareId == shareId }
    }

    /// Get the local image for a shared image
    func getLocalImage(forShareId shareId: String) -> LocalCosmosImage? {
        let images = getLocalImages()
        return images.first { $0.originalShareId == shareId }
    }

    // MARK: - Metadata Storage

    private func getLocalImages() -> [LocalCosmosImage] {
        guard let data = UserDefaults.standard.data(forKey: metadataKey),
              let images = try? JSONDecoder().decode([LocalCosmosImage].self, from: data) else {
            return []
        }
        return images
    }

    private func saveLocalImages(_ images: [LocalCosmosImage]) {
        if let data = try? JSONEncoder().encode(images) {
            UserDefaults.standard.set(data, forKey: metadataKey)
        }
    }

    // MARK: - Cleanup

    /// Clean up old images (keep only recent ones)
    func cleanupOldImages(keepCount: Int = 30) {
        var images = getLocalImages()

        // Sort by creation date, newest first
        images.sort { $0.createdAt > $1.createdAt }

        // Remove old images beyond keepCount
        if images.count > keepCount {
            let imagesToRemove = images.suffix(from: keepCount)
            for image in imagesToRemove {
                try? deleteLocalImage(id: image.id)
            }
        }
    }
}

// MARK: - Local Cosmos Image Model

struct LocalCosmosImage: Codable, Identifiable {
    var id: String
    var fileName: String
    var uploadedByUserId: String
    var createdAt: Date
    var isShared: Bool
    var sharedWithCouplingId: String?
    var originalShareId: String?  // ID of the shared image this was downloaded from
}

// MARK: - Errors

enum LocalImageError: LocalizedError {
    case accessDenied
    case fileNotFound
    case saveFailed
    case downloadFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Cannot access the image file"
        case .fileNotFound:
            return "Image file not found"
        case .saveFailed:
            return "Failed to save image file"
        case .downloadFailed:
            return "Failed to download image file"
        }
    }
}
