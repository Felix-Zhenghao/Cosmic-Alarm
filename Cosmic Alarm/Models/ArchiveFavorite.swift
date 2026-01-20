//
//  ArchiveFavorite.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

struct ArchiveFavorite: Identifiable, Codable {
    @DocumentID var id: String?
    var userId: String
    var cosmosEntryId: String
    var createdAt: Date

    init(
        id: String? = nil,
        userId: String,
        cosmosEntryId: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.cosmosEntryId = cosmosEntryId
        self.createdAt = createdAt
    }
}
