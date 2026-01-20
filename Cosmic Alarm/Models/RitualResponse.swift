//
//  RitualResponse.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

struct RitualResponse: Identifiable, Codable {
    @DocumentID var id: String?
    var cosmosEntryId: String
    var userId: String
    var hasHeart: Bool
    var messageText: String?
    var sentAt: Date
    var readByMaintainer: Bool
    var readAt: Date?

    init(
        id: String? = nil,
        cosmosEntryId: String,
        userId: String,
        hasHeart: Bool = false,
        messageText: String? = nil,
        sentAt: Date = Date(),
        readByMaintainer: Bool = false,
        readAt: Date? = nil
    ) {
        self.id = id
        self.cosmosEntryId = cosmosEntryId
        self.userId = userId
        self.hasHeart = hasHeart
        self.messageText = messageText
        self.sentAt = sentAt
        self.readByMaintainer = readByMaintainer
        self.readAt = readAt
    }
}
