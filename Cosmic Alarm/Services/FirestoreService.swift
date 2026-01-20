//
//  FirestoreService.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore
import Combine

class FirestoreService: ObservableObject {
    private let db = Firestore.firestore()

    // MARK: - User Operations

    func createUser(_ user: User) async throws {
        guard let userId = user.id else { throw FirestoreError.missingId }
        let encodedData = try Firestore.Encoder().encode(user)
        try await db.collection("users").document(userId).setData(encodedData)
    }

    func getUser(id: String) async throws -> User? {
        let document = try await db.collection("users").document(id).getDocument()
        guard document.exists else { return nil }
        return try document.data(as: User.self)
    }

    func getUserByEmail(_ email: String) async throws -> User? {
        let snapshot = try await db.collection("users")
            .whereField("email", isEqualTo: email)
            .limit(to: 1)
            .getDocuments()
        return try snapshot.documents.first?.data(as: User.self)
    }

    func updateUser(_ user: User) async throws {
        guard let userId = user.id else { throw FirestoreError.missingId }
        var updatedUser = user
        updatedUser.updatedAt = Date()
        let encodedData = try Firestore.Encoder().encode(updatedUser)
        try await db.collection("users").document(userId).setData(encodedData, merge: true)
    }

    func updateUserSettings(userId: String, settings: UserSettings) async throws {
        try await db.collection("users").document(userId).updateData([
            "settings": try Firestore.Encoder().encode(settings),
            "updatedAt": Date()
        ])
    }

    func userListener(id: String, completion: @escaping (User?) -> Void) -> ListenerRegistration {
        return db.collection("users").document(id).addSnapshotListener { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                completion(nil)
                return
            }
            let user = try? snapshot.data(as: User.self)
            completion(user)
        }
    }

    // MARK: - Coupling Operations

    func createCoupling(_ coupling: Coupling) async throws -> String {
        let ref = try db.collection("couplings").addDocument(from: coupling)
        return ref.documentID
    }

    func getCoupling(id: String) async throws -> Coupling? {
        let document = try await db.collection("couplings").document(id).getDocument()
        guard document.exists else { return nil }
        return try document.data(as: Coupling.self)
    }

    func updateCoupling(_ coupling: Coupling) async throws {
        guard let couplingId = coupling.id else { throw FirestoreError.missingId }
        let encodedData = try Firestore.Encoder().encode(coupling)
        try await db.collection("couplings").document(couplingId).setData(encodedData, merge: true)
    }

    func deleteCoupling(id: String) async throws {
        try await db.collection("couplings").document(id).delete()
    }

    func getPendingCouplingForUser(email: String) async throws -> Coupling? {
        let snapshot = try await db.collection("couplings")
            .whereField("inviteeEmail", isEqualTo: email)
            .whereField("status", isEqualTo: CouplingStatus.pending.rawValue)
            .limit(to: 1)
            .getDocuments()
        return try snapshot.documents.first?.data(as: Coupling.self)
    }

    func couplingListener(id: String, completion: @escaping (Coupling?) -> Void) -> ListenerRegistration {
        return db.collection("couplings").document(id).addSnapshotListener { snapshot, error in
            guard let snapshot = snapshot, error == nil else {
                completion(nil)
                return
            }
            let coupling = try? snapshot.data(as: Coupling.self)
            completion(coupling)
        }
    }

    /// Get all coupling IDs where the user was ever a maintainer or user (past and present partnerships)
    /// This ensures all historical entries are accessible in the archive
    func getAllCouplingIds(userId: String) async throws -> [String] {
        var couplingIds = Set<String>()

        // Always include user's own ID for entries created when uncoupled
        couplingIds.insert(userId)

        // Query 1: Find couplings where user was the maintainer
        let maintainerSnapshot = try await db.collection("couplings")
            .whereField("maintainerId", isEqualTo: userId)
            .getDocuments()

        for document in maintainerSnapshot.documents {
            couplingIds.insert(document.documentID)
        }

        // Query 2: Find couplings where user was the user (not maintainer)
        let userSnapshot = try await db.collection("couplings")
            .whereField("userId", isEqualTo: userId)
            .getDocuments()

        for document in userSnapshot.documents {
            couplingIds.insert(document.documentID)
        }

        return Array(couplingIds)
    }

    // MARK: - Cosmos Entry Operations

    func createCosmosEntry(_ entry: CosmosEntry) async throws -> String {
        let ref = try db.collection("cosmosEntries").addDocument(from: entry)
        return ref.documentID
    }

    func updateCosmosEntry(_ entry: CosmosEntry) async throws {
        guard let entryId = entry.id else { return }
        let encodedData = try Firestore.Encoder().encode(entry)
        try await db.collection("cosmosEntries").document(entryId).setData(encodedData)
    }

    func getCurrentCosmosEntry(couplingId: String) async throws -> CosmosEntry? {
        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", isEqualTo: couplingId)
            .whereField("isCurrent", isEqualTo: true)
            .limit(to: 1)
            .getDocuments()
        return try snapshot.documents.first?.data(as: CosmosEntry.self)
    }

    /// Get current cosmos entry from multiple couplingIds (returns the most recent one)
    func getCurrentCosmosEntry(couplingIds: [String]) async throws -> CosmosEntry? {
        guard !couplingIds.isEmpty else { return nil }

        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .whereField("isCurrent", isEqualTo: true)
            .getDocuments()

        let entries = try snapshot.documents.compactMap { try $0.data(as: CosmosEntry.self) }
        // Return the most recently uploaded current entry
        return entries.sorted { $0.uploadedAt > $1.uploadedAt }.first
    }

    func getArchivedEntries(couplingId: String, limit: Int = 20, offset: Int = 0) async throws -> [CosmosEntry] {
        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", isEqualTo: couplingId)
            .whereField("isCurrent", isEqualTo: false)
            .order(by: "uploadedAt", descending: true)
            .limit(to: limit)
            .getDocuments()
        return try snapshot.documents.compactMap { try $0.data(as: CosmosEntry.self) }
    }

    /// Get archived entries from multiple couplingIds (for users who may have entries from before/after partnerships)
    func getArchivedEntries(couplingIds: [String], limit: Int = 50) async throws -> [CosmosEntry] {
        guard !couplingIds.isEmpty else { return [] }

        // Firestore 'in' query supports up to 30 values
        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .whereField("isCurrent", isEqualTo: false)
            .getDocuments()

        let entries = try snapshot.documents.compactMap { try $0.data(as: CosmosEntry.self) }
        // Sort client-side and apply limit
        return Array(entries.sorted { $0.uploadedAt > $1.uploadedAt }.prefix(limit))
    }

    /// Get all entries (current + archived) from multiple couplingIds
    func getAllEntries(couplingIds: [String], limit: Int = 50) async throws -> [CosmosEntry] {
        guard !couplingIds.isEmpty else { return [] }

        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .getDocuments()

        let entries = try snapshot.documents.compactMap { try $0.data(as: CosmosEntry.self) }
        // Sort by uploadedAt descending
        return Array(entries.sorted { $0.uploadedAt > $1.uploadedAt }.prefix(limit))
    }

    func archiveCurrentEntry(couplingId: String) async throws {
        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", isEqualTo: couplingId)
            .whereField("isCurrent", isEqualTo: true)
            .getDocuments()

        for document in snapshot.documents {
            try await document.reference.updateData([
                "isCurrent": false,
                "archivedAt": Date()
            ])
        }
    }

    /// Archive current entries from multiple couplingIds
    func archiveCurrentEntries(couplingIds: [String]) async throws {
        guard !couplingIds.isEmpty else { return }

        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .whereField("isCurrent", isEqualTo: true)
            .getDocuments()

        for document in snapshot.documents {
            try await document.reference.updateData([
                "isCurrent": false,
                "archivedAt": Date()
            ])
        }
    }

    /// Clean up duplicate current entries - keep only the most recent one, archive the rest
    func cleanupDuplicateCurrentEntries(couplingIds: [String]) async throws {
        guard !couplingIds.isEmpty else { return }

        let snapshot = try await db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .whereField("isCurrent", isEqualTo: true)
            .getDocuments()

        let entries = try snapshot.documents.compactMap { try $0.data(as: CosmosEntry.self) }

        // If there's more than one current entry, archive all but the most recent
        if entries.count > 1 {
            let sortedEntries = entries.sorted { $0.uploadedAt > $1.uploadedAt }
            // Keep the first one (most recent), archive the rest
            for entry in sortedEntries.dropFirst() {
                if let entryId = entry.id {
                    try await db.collection("cosmosEntries").document(entryId).updateData([
                        "isCurrent": false,
                        "archivedAt": Date()
                    ])
                }
            }
        }
    }

    func cosmosEntryListener(couplingId: String, completion: @escaping (CosmosEntry?) -> Void) -> ListenerRegistration {
        return db.collection("cosmosEntries")
            .whereField("couplingId", isEqualTo: couplingId)
            .whereField("isCurrent", isEqualTo: true)
            .limit(to: 1)
            .addSnapshotListener { snapshot, error in
                guard let snapshot = snapshot, error == nil else {
                    completion(nil)
                    return
                }
                let entry = try? snapshot.documents.first?.data(as: CosmosEntry.self)
                completion(entry)
            }
    }

    /// Listen for current cosmos entry from multiple couplingIds
    func cosmosEntryListener(couplingIds: [String], completion: @escaping (CosmosEntry?) -> Void) -> ListenerRegistration {
        return db.collection("cosmosEntries")
            .whereField("couplingId", in: couplingIds)
            .whereField("isCurrent", isEqualTo: true)
            .addSnapshotListener { snapshot, error in
                guard let snapshot = snapshot, error == nil else {
                    completion(nil)
                    return
                }
                let entries = snapshot.documents.compactMap { try? $0.data(as: CosmosEntry.self) }
                // Return the most recently uploaded current entry
                let entry = entries.sorted { $0.uploadedAt > $1.uploadedAt }.first
                completion(entry)
            }
    }

    // MARK: - Ritual Response Operations

    func createOrUpdateRitualResponse(_ response: RitualResponse) async throws {
        let snapshot = try await db.collection("ritualResponses")
            .whereField("cosmosEntryId", isEqualTo: response.cosmosEntryId)
            .whereField("userId", isEqualTo: response.userId)
            .limit(to: 1)
            .getDocuments()

        if let existingDoc = snapshot.documents.first {
            try await existingDoc.reference.updateData([
                "hasHeart": response.hasHeart,
                "messageText": response.messageText as Any,
                "sentAt": Date()
            ])
        } else {
            _ = try db.collection("ritualResponses").addDocument(from: response)
        }
    }

    func getRitualResponse(cosmosEntryId: String, userId: String) async throws -> RitualResponse? {
        let snapshot = try await db.collection("ritualResponses")
            .whereField("cosmosEntryId", isEqualTo: cosmosEntryId)
            .whereField("userId", isEqualTo: userId)
            .limit(to: 1)
            .getDocuments()
        return try snapshot.documents.first?.data(as: RitualResponse.self)
    }

    func getUnreadResponses(maintainerId: String) async throws -> [RitualResponse] {
        let snapshot = try await db.collection("ritualResponses")
            .whereField("readByMaintainer", isEqualTo: false)
            .order(by: "sentAt", descending: true)
            .getDocuments()
        return try snapshot.documents.compactMap { try $0.data(as: RitualResponse.self) }
    }

    func markResponseAsRead(responseId: String) async throws {
        try await db.collection("ritualResponses").document(responseId).updateData([
            "readByMaintainer": true,
            "readAt": Date()
        ])
    }

    // MARK: - Audio Asset Operations

    func getAudioAssets(couplingId: String?) async throws -> [AudioAsset] {
        guard let couplingId = couplingId else {
            return []
        }

        let snapshot = try await db.collection("audioAssets")
            .whereField("couplingId", isEqualTo: couplingId)
            .order(by: "createdAt", descending: true)
            .getDocuments()

        return try snapshot.documents.compactMap { try $0.data(as: AudioAsset.self) }
    }

    func createAudioAsset(_ asset: AudioAsset) async throws -> String {
        let ref = try db.collection("audioAssets").addDocument(from: asset)
        return ref.documentID
    }

    func deleteAudioAsset(id: String) async throws {
        try await db.collection("audioAssets").document(id).delete()
    }

    // MARK: - Shared Audio Asset Operations

    func getSharedAudioAssets(couplingId: String) async throws -> [SharedAudioAsset] {
        let snapshot = try await db.collection("sharedAudioAssets")
            .whereField("couplingId", isEqualTo: couplingId)
            .getDocuments()
        let assets = try snapshot.documents.compactMap { try $0.data(as: SharedAudioAsset.self) }
        // Sort client-side to avoid needing a composite index
        return assets.sorted { $0.createdAt > $1.createdAt }
    }

    func getSharedAudioAsset(id: String) async throws -> SharedAudioAsset? {
        let document = try await db.collection("sharedAudioAssets").document(id).getDocument()
        guard document.exists else { return nil }
        return try document.data(as: SharedAudioAsset.self)
    }

    func createSharedAudioAsset(_ asset: SharedAudioAsset) async throws -> String {
        let ref = try db.collection("sharedAudioAssets").addDocument(from: asset)
        return ref.documentID
    }

    func markSharedAudioAsDownloaded(id: String) async throws {
        try await db.collection("sharedAudioAssets").document(id).updateData([
            "downloadedByPartner": true
        ])
    }

    func deleteSharedAudioAsset(id: String) async throws {
        try await db.collection("sharedAudioAssets").document(id).delete()
    }

    // MARK: - Notification Operations

    func createNotification(_ notification: AppNotification) async throws {
        _ = try db.collection("notifications").addDocument(from: notification)
    }

    func getNotifications(userId: String) async throws -> [AppNotification] {
        let snapshot = try await db.collection("notifications")
            .whereField("recipientUserId", isEqualTo: userId)
            .getDocuments()
        let notifications = try snapshot.documents.compactMap { try $0.data(as: AppNotification.self) }
        // Sort client-side to avoid needing a composite index
        return Array(notifications.sorted { $0.createdAt > $1.createdAt }.prefix(50))
    }

    func markNotificationAsRead(id: String) async throws {
        try await db.collection("notifications").document(id).updateData([
            "isRead": true
        ])
    }

    func updateNotificationActionStatus(id: String, status: NotificationActionStatus) async throws {
        try await db.collection("notifications").document(id).updateData([
            "actionStatus": status.rawValue,
            "isRead": true
        ])
    }

    func deleteNotification(id: String) async throws {
        try await db.collection("notifications").document(id).delete()
    }

    func deleteNotificationsByRelatedEntity(relatedEntityId: String) async throws {
        let snapshot = try await db.collection("notifications")
            .whereField("relatedEntityId", isEqualTo: relatedEntityId)
            .getDocuments()
        for document in snapshot.documents {
            try await document.reference.delete()
        }
    }

    func notificationsListener(userId: String, completion: @escaping ([AppNotification]) -> Void) -> ListenerRegistration {
        return db.collection("notifications")
            .whereField("recipientUserId", isEqualTo: userId)
            .addSnapshotListener { snapshot, error in
                guard let snapshot = snapshot, error == nil else {
                    print("Notifications listener error: \(error?.localizedDescription ?? "unknown")")
                    completion([])
                    return
                }
                let notifications = snapshot.documents.compactMap { try? $0.data(as: AppNotification.self) }
                // Sort client-side to avoid needing a composite index
                let sortedNotifications = notifications.sorted { $0.createdAt > $1.createdAt }
                completion(Array(sortedNotifications.prefix(50)))
            }
    }

    // MARK: - Archive Favorite Operations

    func addFavorite(userId: String, cosmosEntryId: String) async throws {
        let favorite = ArchiveFavorite(userId: userId, cosmosEntryId: cosmosEntryId)
        _ = try db.collection("archiveFavorites").addDocument(from: favorite)
    }

    func removeFavorite(userId: String, cosmosEntryId: String) async throws {
        let snapshot = try await db.collection("archiveFavorites")
            .whereField("userId", isEqualTo: userId)
            .whereField("cosmosEntryId", isEqualTo: cosmosEntryId)
            .getDocuments()

        for document in snapshot.documents {
            try await document.reference.delete()
        }
    }

    func getFavorites(userId: String) async throws -> [String] {
        let snapshot = try await db.collection("archiveFavorites")
            .whereField("userId", isEqualTo: userId)
            .getDocuments()
        return snapshot.documents.compactMap { doc -> String? in
            let favorite = try? doc.data(as: ArchiveFavorite.self)
            return favorite?.cosmosEntryId
        }
    }
}

enum FirestoreError: LocalizedError {
    case missingId
    case documentNotFound
    case encodingError
    case decodingError

    var errorDescription: String? {
        switch self {
        case .missingId:
            return "Document ID is missing"
        case .documentNotFound:
            return "Document not found"
        case .encodingError:
            return "Failed to encode data"
        case .decodingError:
            return "Failed to decode data"
        }
    }
}
