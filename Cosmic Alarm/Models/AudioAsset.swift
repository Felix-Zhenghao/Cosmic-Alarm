//
//  AudioAsset.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

struct AudioAsset: Identifiable, Codable {
    @DocumentID var id: String?
    var couplingId: String?
    var uploadedByUserId: String?
    var name: String
    var fileUrl: String
    var duration: Int
    var isDefault: Bool
    var createdAt: Date

    init(
        id: String? = nil,
        couplingId: String? = nil,
        uploadedByUserId: String? = nil,
        name: String,
        fileUrl: String,
        duration: Int,
        isDefault: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.couplingId = couplingId
        self.uploadedByUserId = uploadedByUserId
        self.name = name
        self.fileUrl = fileUrl
        self.duration = duration
        self.isDefault = isDefault
        self.createdAt = createdAt
    }

    var formattedDuration: String {
        let minutes = duration / 60
        let seconds = duration % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
}

