//
//  User.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

enum UserRole: String, Codable {
    case maintainer
    case user
    case uncoupled
}

struct UserSettings: Codable {
    var alarmTime: Date?
    var alarmEnabled: Bool
    var selectedSoundId: String
    var notificationsEnabled: Bool
    var hapticFeedbackEnabled: Bool
    var lastNotificationViewedAt: Date?

    init(
        alarmTime: Date? = nil,
        alarmEnabled: Bool = false,
        selectedSoundId: String = "default_nebula_rising",
        notificationsEnabled: Bool = true,
        hapticFeedbackEnabled: Bool = true,
        lastNotificationViewedAt: Date? = nil
    ) {
        self.alarmTime = alarmTime
        self.alarmEnabled = alarmEnabled
        self.selectedSoundId = selectedSoundId
        self.notificationsEnabled = notificationsEnabled
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.lastNotificationViewedAt = lastNotificationViewedAt
    }
}

struct User: Identifiable, Codable {
    @DocumentID var id: String?
    var googleAccountId: String
    var email: String
    var displayName: String
    var profileImageUrl: String?
    var role: UserRole
    var coupledWithUserId: String?
    var couplingId: String?
    var settings: UserSettings
    var createdAt: Date
    var updatedAt: Date

    init(
        id: String? = nil,
        googleAccountId: String,
        email: String,
        displayName: String,
        profileImageUrl: String? = nil,
        role: UserRole = .uncoupled,
        coupledWithUserId: String? = nil,
        couplingId: String? = nil,
        settings: UserSettings = UserSettings(),
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.googleAccountId = googleAccountId
        self.email = email
        self.displayName = displayName
        self.profileImageUrl = profileImageUrl
        self.role = role
        self.coupledWithUserId = coupledWithUserId
        self.couplingId = couplingId
        self.settings = settings
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var isCoupled: Bool {
        return role != .uncoupled && couplingId != nil
    }

    var isMaintainer: Bool {
        return role == .maintainer
    }
}
