//
//  Notification.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

enum NotificationType: String, Codable {
    case partnershipRequest = "partnership_request"
    case partnershipRequestAccepted = "partnership_request_accepted"
    case partnershipRequestDeclined = "partnership_request_declined"
    case curatorRole = "curator_role"
    case roleChangeAccepted = "role_change_accepted"
    case roleChangeDeclined = "role_change_declined"
    case ritualResponse = "ritual_response"
    case partnershipEnded = "partnership_ended"
    case audioAssetShared = "audio_asset_shared"
}

enum NotificationActionStatus: String, Codable {
    case pending
    case accepted
    case declined
}

struct AppNotification: Identifiable, Codable {
    @DocumentID var id: String?
    var recipientUserId: String
    var senderUserId: String?
    var senderName: String?
    var senderProfileImageUrl: String?
    var type: NotificationType
    var title: String
    var body: String
    var relatedEntityId: String?
    var isRead: Bool
    var actionStatus: NotificationActionStatus
    var createdAt: Date

    init(
        id: String? = nil,
        recipientUserId: String,
        senderUserId: String? = nil,
        senderName: String? = nil,
        senderProfileImageUrl: String? = nil,
        type: NotificationType,
        title: String,
        body: String,
        relatedEntityId: String? = nil,
        isRead: Bool = false,
        actionStatus: NotificationActionStatus = .pending,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.recipientUserId = recipientUserId
        self.senderUserId = senderUserId
        self.senderName = senderName
        self.senderProfileImageUrl = senderProfileImageUrl
        self.type = type
        self.title = title
        self.body = body
        self.relatedEntityId = relatedEntityId
        self.isRead = isRead
        self.actionStatus = actionStatus
        self.createdAt = createdAt
    }

    var timeAgo: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: createdAt, relativeTo: Date())
    }
}
