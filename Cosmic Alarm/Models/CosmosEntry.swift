//
//  CosmosEntry.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

struct ImageCropData: Codable {
    var zoomLevel: Double
    var offsetX: Double
    var offsetY: Double

    init(zoomLevel: Double = 1.0, offsetX: Double = 0, offsetY: Double = 0) {
        self.zoomLevel = zoomLevel
        self.offsetX = offsetX
        self.offsetY = offsetY
    }
}

struct CosmosEntry: Identifiable, Codable {
    @DocumentID var id: String?
    var couplingId: String
    var maintainerId: String
    var imageUrl: String              // Firebase URL or empty for local-only
    var localImageId: String?         // Local image ID for local-first storage
    var imageCropData: ImageCropData
    var description: String
    var uploadedAt: Date
    var archivedAt: Date?
    var isCurrent: Bool
    var isLocalOnly: Bool             // True if not shared with partner

    init(
        id: String? = nil,
        couplingId: String,
        maintainerId: String,
        imageUrl: String = "",
        localImageId: String? = nil,
        imageCropData: ImageCropData = ImageCropData(),
        description: String,
        uploadedAt: Date = Date(),
        archivedAt: Date? = nil,
        isCurrent: Bool = true,
        isLocalOnly: Bool = false
    ) {
        self.id = id
        self.couplingId = couplingId
        self.maintainerId = maintainerId
        self.imageUrl = imageUrl
        self.localImageId = localImageId
        self.imageCropData = imageCropData
        self.description = description
        self.uploadedAt = uploadedAt
        self.archivedAt = archivedAt
        self.isCurrent = isCurrent
        self.isLocalOnly = isLocalOnly
    }

    /// Get the effective image URL (local file URL or remote URL)
    var effectiveImageUrl: String? {
        // If we have a local image ID, try to resolve it
        if let localId = localImageId {
            // First, try to get from LocalImageManager metadata
            if let localImage = LocalImageManager.shared.getLocalImage(id: localId),
               let localUrl = LocalImageManager.shared.getLocalFileURL(fileName: localImage.fileName) {
                return localUrl.absoluteString
            }

            // Fallback: construct filename directly from localImageId
            // The naming convention is {localImageId}.jpg
            let constructedFileName = "\(localId).jpg"
            if let localUrl = LocalImageManager.shared.getLocalFileURL(fileName: constructedFileName) {
                return localUrl.absoluteString
            }
        }

        // Otherwise use the remote URL if available
        return imageUrl.isEmpty ? nil : imageUrl
    }
}
