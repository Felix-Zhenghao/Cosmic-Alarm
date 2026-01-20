//
//  StorageService.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseStorage
import UIKit

class StorageService {
    private let storage = Storage.storage()

    // MARK: - Image Upload

    func uploadCosmosImage(_ image: UIImage, couplingId: String) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw StorageError.imageConversionFailed
        }

        let fileName = "\(UUID().uuidString).jpg"
        let path = "cosmos/\(couplingId)/\(fileName)"
        let ref = storage.reference().child(path)

        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        _ = try await ref.putDataAsync(imageData, metadata: metadata)
        let downloadURL = try await ref.downloadURL()

        return downloadURL.absoluteString
    }

    func uploadProfileImage(_ image: UIImage, userId: String) async throws -> String {
        guard let imageData = image.jpegData(compressionQuality: 0.7) else {
            throw StorageError.imageConversionFailed
        }

        let fileName = "profile.jpg"
        let path = "profiles/\(userId)/\(fileName)"
        let ref = storage.reference().child(path)

        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"

        _ = try await ref.putDataAsync(imageData, metadata: metadata)
        let downloadURL = try await ref.downloadURL()

        return downloadURL.absoluteString
    }

    // MARK: - Audio Upload

    func uploadAudioFile(_ fileURL: URL, couplingId: String) async throws -> (url: String, duration: Int) {
        let data = try Data(contentsOf: fileURL)

        guard data.count <= 20 * 1024 * 1024 else {
            throw StorageError.fileTooLarge
        }

        let fileName = "\(UUID().uuidString).\(fileURL.pathExtension)"
        let path = "audio/\(couplingId)/\(fileName)"
        let ref = storage.reference().child(path)

        let metadata = StorageMetadata()
        metadata.contentType = "audio/\(fileURL.pathExtension)"

        _ = try await ref.putDataAsync(data, metadata: metadata)
        let downloadURL = try await ref.downloadURL()

        let duration = try await getAudioDuration(from: fileURL)

        return (downloadURL.absoluteString, duration)
    }

    private func getAudioDuration(from url: URL) async throws -> Int {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        return Int(CMTimeGetSeconds(duration))
    }

    // MARK: - Delete

    func deleteFile(at url: String) async throws {
        let ref = storage.reference(forURL: url)
        try await ref.delete()
    }
}

import AVFoundation

enum StorageError: LocalizedError {
    case imageConversionFailed
    case fileTooLarge
    case invalidFileFormat
    case uploadFailed

    var errorDescription: String? {
        switch self {
        case .imageConversionFailed:
            return "Failed to convert image"
        case .fileTooLarge:
            return "File exceeds maximum size of 20MB"
        case .invalidFileFormat:
            return "Invalid file format"
        case .uploadFailed:
            return "Upload failed"
        }
    }
}
