//
//  AppState.swift
//  Cosmic Alarm
//

import Foundation
import Combine
import FirebaseFirestore

enum AppScreen {
    case loading  // Initial loading while checking auth
    case login
    case waiting
    case alarming
    case rising
    case settings
}

@MainActor
class AppState: ObservableObject {
    // MARK: - Published Properties
    @Published var currentScreen: AppScreen = .loading
    @Published var currentUser: User?
    @Published var partner: User?
    @Published var coupling: Coupling?
    @Published var currentCosmosEntry: CosmosEntry?
    @Published var notifications: [AppNotification] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    // Alarm state
    @Published var hasHeartedCurrentCosmos = false
    @Published var currentResponse: RitualResponse?
    @Published var shouldShowSetAlarm = false

    // Draft message for rising state (cached between view presentations)
    @Published var draftRisingMessage = ""

    // MARK: - Services
    let authService: AuthenticationService
    let firestoreService: FirestoreService
    let storageService: StorageService
    let alarmService: AlarmService

    // MARK: - Listeners
    private var userListener: ListenerRegistration?
    private var couplingListener: ListenerRegistration?
    private var cosmosListener: ListenerRegistration?
    private var notificationsListener: ListenerRegistration?
    private var cancellables = Set<AnyCancellable>()

    init() {
        self.authService = AuthenticationService()
        self.firestoreService = FirestoreService()
        self.storageService = StorageService()
        self.alarmService = AlarmService.shared

        setupAuthObserver()
        setupAlarmNotificationObservers()
    }

    private func setupAlarmNotificationObservers() {
        // Listen for alarm triggered notification
        NotificationCenter.default.addObserver(
            forName: .alarmTriggered,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let soundId = notification.userInfo?["soundId"] as? String
            Task { @MainActor in
                self?.handleAlarmTriggered(soundId: soundId)
            }
        }

        // Listen for alarm snoozed notification
        NotificationCenter.default.addObserver(
            forName: .alarmSnoozed,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleAlarmSnoozed()
            }
        }

        // Listen for alarm dismissed notification
        NotificationCenter.default.addObserver(
            forName: .alarmDismissed,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleAlarmDismissed()
            }
        }
    }

    private func handleAlarmTriggered(soundId: String? = nil) {
        // Use soundId from notification if available, otherwise fall back to user settings
        let effectiveSoundId = soundId ?? currentUser?.settings.selectedSoundId ?? ""
        alarmService.triggerAlarm(soundId: effectiveSoundId)
        currentScreen = .alarming
    }

    private func handleAlarmSnoozed() {
        alarmService.snoozeAlarm()
        currentScreen = .waiting
    }

    private func handleAlarmDismissed() {
        alarmService.dismissAlarm()
        // Skip rising screen if user has no active partner
        if coupling?.status == .active {
            currentScreen = .rising
        } else {
            // Show set alarm page for users without partner
            shouldShowSetAlarm = true
            currentScreen = .waiting
        }
    }

    private func setupAuthObserver() {
        // Use dropFirst to skip initial value, then handle auth state changes
        authService.$isAuthenticated
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAuthenticated in
                if isAuthenticated {
                    Task {
                        await self?.loadUserData()
                    }
                } else {
                    self?.clearUserData()
                    self?.currentScreen = .login
                }
            }
            .store(in: &cancellables)

        // Check initial auth state after a brief delay to allow Firebase to restore session
        Task {
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second
            if authService.isAuthenticated {
                await loadUserData()
            } else {
                currentScreen = .login
            }
        }

        alarmService.$isAlarming
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isAlarming in
                if isAlarming {
                    self?.currentScreen = .alarming
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Authentication

    func signInWithGoogle() async {
        isLoading = true
        errorMessage = nil

        do {
            try await authService.signInWithGoogle()
            await loadUserData()
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    func signOut() {
        do {
            try authService.signOut()
            clearUserData()
            currentScreen = .login
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - User Data

    func loadUserData() async {
        guard let userId = authService.userId else { return }

        isLoading = true

        do {
            // Try to get existing user
            if let user = try await firestoreService.getUser(id: userId) {
                self.currentUser = user
            } else {
                // Create new user
                let newUser = User(
                    id: userId,
                    googleAccountId: userId,
                    email: authService.userEmail ?? "",
                    displayName: authService.userDisplayName ?? "User",
                    profileImageUrl: authService.userPhotoURL?.absoluteString
                )
                try await firestoreService.createUser(newUser)
                self.currentUser = newUser
            }

            setupUserListener(userId: userId)

            if let couplingId = currentUser?.couplingId {
                await loadCouplingData(couplingId: couplingId)
            } else {
                // Setup cosmos listener for personal cosmos (no partner)
                setupCosmosListener(couplingIds: [userId])
            }

            setupNotificationsListener(userId: userId)

            // Restore alarm background keep-alive if alarm is enabled
            if let settings = currentUser?.settings, settings.alarmEnabled {
                alarmService.restoreAlarmStateIfNeeded(
                    alarmTime: settings.alarmTime,
                    soundId: settings.selectedSoundId,
                    alarmEnabled: settings.alarmEnabled
                )
            }

            currentScreen = .waiting
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }

    private func setupUserListener(userId: String) {
        userListener?.remove()
        userListener = firestoreService.userListener(id: userId) { [weak self] user in
            Task { @MainActor in
                self?.currentUser = user

                if let couplingId = user?.couplingId, self?.coupling?.id != couplingId {
                    await self?.loadCouplingData(couplingId: couplingId)
                }
            }
        }
    }

    private func loadCouplingData(couplingId: String) async {
        do {
            coupling = try await firestoreService.getCoupling(id: couplingId)

            if let coupling = coupling {
                setupCouplingListener(couplingId: couplingId)
                await loadPartner()
                // Listen to both personal entries (userId) and partnership entries (couplingId)
                if let userId = currentUser?.id {
                    setupCosmosListener(couplingIds: [userId, couplingId])
                } else {
                    setupCosmosListener(couplingIds: [couplingId])
                }
            }
        } catch {
            print("Failed to load coupling: \(error)")
        }
    }

    private func setupCouplingListener(couplingId: String) {
        couplingListener?.remove()
        couplingListener = firestoreService.couplingListener(id: couplingId) { [weak self] coupling in
            Task { @MainActor in
                guard let self = self else { return }
                let previousCoupling = self.coupling
                self.coupling = coupling

                // Reload both current user and partner data if coupling roles changed (maintainerId/userId swapped)
                if let coupling = coupling,
                   let previousCoupling = previousCoupling,
                   (coupling.maintainerId != previousCoupling.maintainerId ||
                    coupling.userId != previousCoupling.userId) {
                    await self.reloadCurrentUser()
                    await self.loadPartner()
                }
            }
        }
    }

    private func reloadCurrentUser() async {
        guard let userId = currentUser?.id else { return }
        do {
            currentUser = try await firestoreService.getUser(id: userId)
        } catch {
            print("Failed to reload current user: \(error)")
        }
    }

    private func loadPartner() async {
        guard let coupling = coupling, let userId = currentUser?.id else { return }

        let partnerId = coupling.maintainerId == userId ? coupling.userId : coupling.maintainerId

        do {
            partner = try await firestoreService.getUser(id: partnerId)
        } catch {
            print("Failed to load partner: \(error)")
        }
    }

    private func setupCosmosListener(couplingIds: [String]) {
        cosmosListener?.remove()

        // First, clean up any duplicate current entries (keep only most recent)
        Task {
            try? await firestoreService.cleanupDuplicateCurrentEntries(couplingIds: couplingIds)
        }

        cosmosListener = firestoreService.cosmosEntryListener(couplingIds: couplingIds) { [weak self] entry in
            Task { @MainActor in
                guard let self = self else { return }
                self.currentCosmosEntry = entry

                // If this entry is from partner and has a remote image, download it locally
                if let entry = entry,
                   let userId = self.currentUser?.id,
                   entry.maintainerId != userId,
                   !entry.imageUrl.isEmpty,
                   entry.localImageId == nil {
                    await self.downloadPartnerImage(entry: entry)
                }
            }
        }
    }

    /// Download partner's cosmos image locally and delete from Firebase
    private func downloadPartnerImage(entry: CosmosEntry) async {
        guard let userId = currentUser?.id,
              let entryId = entry.id,
              let remoteUrl = URL(string: entry.imageUrl) else { return }

        do {
            // Download image to local storage
            let localImage = try await LocalImageManager.shared.downloadAndSaveImage(
                from: remoteUrl,
                userId: userId,
                originalShareId: entryId
            )

            // Update the cosmos entry with local image ID
            var updatedEntry = entry
            updatedEntry.localImageId = localImage.id
            try await firestoreService.updateCosmosEntry(updatedEntry)

            // Delete from Firebase Storage
            try await storageService.deleteFile(at: entry.imageUrl)

            print("Successfully downloaded partner image and cleaned up Firebase storage")
        } catch {
            print("Failed to download partner image: \(error)")
        }
    }

    private func setupNotificationsListener(userId: String) {
        notificationsListener?.remove()
        notificationsListener = firestoreService.notificationsListener(userId: userId) { [weak self] notifications in
            Task { @MainActor in
                self?.notifications = notifications
            }
        }
    }

    private func clearUserData() {
        userListener?.remove()
        couplingListener?.remove()
        cosmosListener?.remove()
        notificationsListener?.remove()

        currentUser = nil
        partner = nil
        coupling = nil
        currentCosmosEntry = nil
        notifications = []
    }

    // MARK: - Coupling Actions

    func sendPartnerInvitation(email: String, asMaintainer: Bool) async throws {
        guard let userId = currentUser?.id else { throw AppError.notAuthenticated }

        // Check if user exists
        guard let existingUser = try await firestoreService.getUserByEmail(email) else {
            throw AppError.userNotFound
        }

        // Check if user is uncoupled (available for partnership)
        if existingUser.role != .uncoupled {
            throw AppError.userAlreadyCoupled
        }

        let coupling = Coupling(
            maintainerId: asMaintainer ? userId : existingUser.id!,
            userId: asMaintainer ? existingUser.id! : userId,
            status: .pending,
            initiatedBy: userId,
            inviteeEmail: email
        )

        let couplingId = try await firestoreService.createCoupling(coupling)

        // Update current user
        var updatedUser = currentUser!
        updatedUser.couplingId = couplingId
        updatedUser.role = asMaintainer ? .maintainer : .user
        try await firestoreService.updateUser(updatedUser)

        // Create notification for invitee
        let notification = AppNotification(
            recipientUserId: existingUser.id!,
            senderUserId: userId,
            senderName: currentUser?.displayName,
            senderProfileImageUrl: currentUser?.profileImageUrl,
            type: .partnershipRequest,
            title: "Partnership Request",
            body: "\(currentUser?.displayName ?? "Someone") wants to share a cosmos with you",
            relatedEntityId: couplingId
        )
        try await firestoreService.createNotification(notification)
    }

    func acceptPartnerRequest(couplingId: String) async throws {
        guard let userId = currentUser?.id else { throw AppError.notAuthenticated }

        var coupling = try await firestoreService.getCoupling(id: couplingId)
        guard var coupling = coupling else { throw AppError.couplingNotFound }

        coupling.status = .active
        coupling.coupledAt = Date()

        // Update coupling with the accepting user's ID
        if coupling.maintainerId == "pending" {
            coupling.maintainerId = userId
        } else if coupling.userId == "pending" {
            coupling.userId = userId
        }

        try await firestoreService.updateCoupling(coupling)

        // Update current user
        var updatedUser = currentUser!
        updatedUser.couplingId = couplingId
        updatedUser.coupledWithUserId = coupling.initiatedBy
        updatedUser.role = coupling.maintainerId == userId ? .maintainer : .user
        try await firestoreService.updateUser(updatedUser)

        // Update partner
        if var partnerUser = try await firestoreService.getUser(id: coupling.initiatedBy) {
            partnerUser.coupledWithUserId = userId
            try await firestoreService.updateUser(partnerUser)
        }

        // Notify the sender that their partnership request was accepted
        let notification = AppNotification(
            recipientUserId: coupling.initiatedBy,
            senderUserId: userId,
            senderName: currentUser?.displayName,
            senderProfileImageUrl: currentUser?.profileImageUrl,
            type: .partnershipRequestAccepted,
            title: "Partnership Accepted",
            body: "\(currentUser?.displayName ?? "Your partner") accepted your partnership invitation"
        )
        try await firestoreService.createNotification(notification)
    }

    func declinePartnerRequest(couplingId: String, notificationId: String) async throws {
        guard let userId = currentUser?.id else { throw AppError.notAuthenticated }

        // Get the coupling to find the sender's info
        let coupling = try await firestoreService.getCoupling(id: couplingId)

        // Delete the coupling document
        try await firestoreService.deleteCoupling(id: couplingId)

        // Update the sender's user to clear their coupling state and notify them
        if let senderId = coupling?.initiatedBy,
           var senderUser = try await firestoreService.getUser(id: senderId) {
            senderUser.couplingId = nil
            senderUser.role = .uncoupled
            try await firestoreService.updateUser(senderUser)

            // Notify the sender that their partnership request was declined
            let notification = AppNotification(
                recipientUserId: senderId,
                senderUserId: userId,
                senderName: currentUser?.displayName,
                senderProfileImageUrl: currentUser?.profileImageUrl,
                type: .partnershipRequestDeclined,
                title: "Partnership Declined",
                body: "\(currentUser?.displayName ?? "The user") declined your partnership invitation"
            )
            try await firestoreService.createNotification(notification)
        }
    }

    func cancelPendingInvitation() async throws {
        guard let couplingId = coupling?.id,
              coupling?.status == .pending,
              coupling?.initiatedBy == currentUser?.id else {
            throw AppError.couplingNotFound
        }

        // Delete the coupling
        try await firestoreService.deleteCoupling(id: couplingId)

        // Delete any notifications related to this coupling (the invitation notification)
        try await firestoreService.deleteNotificationsByRelatedEntity(relatedEntityId: couplingId)

        // Update current user to remove coupling reference
        if var updatedUser = currentUser {
            updatedUser.couplingId = nil
            updatedUser.role = .uncoupled
            try await firestoreService.updateUser(updatedUser)
        }

        // Clear local state
        coupling = nil
        couplingListener?.remove()
    }

    func endPartnership(confirmEmail: String) async throws {
        guard let currentUserId = currentUser?.id,
              let userEmail = currentUser?.email,
              userEmail == confirmEmail else {
            throw AppError.emailMismatch
        }

        guard let couplingId = coupling?.id else { throw AppError.couplingNotFound }

        // Fetch fresh coupling data from Firestore
        guard var freshCoupling = try await firestoreService.getCoupling(id: couplingId) else {
            throw AppError.couplingNotFound
        }

        // Determine partner ID from coupling
        let partnerId = freshCoupling.maintainerId == currentUserId ? freshCoupling.userId : freshCoupling.maintainerId

        // Fetch fresh user data for both users from Firestore
        guard var freshCurrentUser = try await firestoreService.getUser(id: currentUserId),
              var freshPartner = try await firestoreService.getUser(id: partnerId) else {
            throw AppError.couplingNotFound
        }

        // Update coupling status
        freshCoupling.status = .uncoupled
        freshCoupling.uncoupledAt = Date()
        try await firestoreService.updateCoupling(freshCoupling)

        // Update current user to uncoupled
        freshCurrentUser.role = .uncoupled
        freshCurrentUser.coupledWithUserId = nil
        freshCurrentUser.couplingId = nil
        try await firestoreService.updateUser(freshCurrentUser)

        // Update partner to uncoupled
        freshPartner.role = .uncoupled
        freshPartner.coupledWithUserId = nil
        freshPartner.couplingId = nil
        try await firestoreService.updateUser(freshPartner)

        // Notify partner
        let notification = AppNotification(
            recipientUserId: partnerId,
            senderUserId: currentUserId,
            type: .partnershipEnded,
            title: "Partnership Ended",
            body: "Your shared archive is now read-only"
        )
        try await firestoreService.createNotification(notification)

        // Update local state
        self.coupling = nil
        self.partner = nil
        self.currentUser = freshCurrentUser
    }

    func requestRoleChange() async throws {
        guard let userId = currentUser?.id,
              let partnerId = partner?.id,
              let couplingId = coupling?.id else {
            throw AppError.notAuthenticated
        }

        let newRole: UserRole = currentUser?.role == .maintainer ? .user : .maintainer

        var updatedCoupling = coupling!
        updatedCoupling.pendingRoleChange = userId
        try await firestoreService.updateCoupling(updatedCoupling)

        let notification = AppNotification(
            recipientUserId: partnerId,
            senderUserId: userId,
            senderName: currentUser?.displayName,
            type: .curatorRole,
            title: "Role Change Request",
            body: "\(currentUser?.displayName ?? "Your partner") wants to become the \(newRole.rawValue.capitalized)",
            relatedEntityId: couplingId
        )
        try await firestoreService.createNotification(notification)
    }

    func acceptRoleChange(couplingId: String, notificationId: String) async throws {
        guard let currentUserId = currentUser?.id else {
            throw AppError.notAuthenticated
        }

        // Fetch fresh coupling data from Firestore using the coupling ID from notification
        guard var freshCoupling = try await firestoreService.getCoupling(id: couplingId) else {
            throw AppError.couplingNotFound
        }

        // Determine partner ID from coupling - the partner is the one who requested the role change
        let partnerId = freshCoupling.maintainerId == currentUserId ? freshCoupling.userId : freshCoupling.maintainerId

        // Fetch fresh user data for both users from Firestore
        guard var freshCurrentUser = try await firestoreService.getUser(id: currentUserId),
              var freshPartner = try await firestoreService.getUser(id: partnerId) else {
            throw AppError.couplingNotFound
        }

        // Swap maintainer and user IDs in coupling
        let tempMaintainerId = freshCoupling.maintainerId
        freshCoupling.maintainerId = freshCoupling.userId
        freshCoupling.userId = tempMaintainerId
        freshCoupling.pendingRoleChange = nil

        try await firestoreService.updateCoupling(freshCoupling)

        // SWAP roles: In a partnership, there's always exactly one maintainer and one user.
        // When a role change is accepted, both sides swap their roles.
        // Store the current roles before swapping
        let currentUserOldRole = freshCurrentUser.role
        let partnerOldRole = freshPartner.role

        // Swap: each person takes the other's role
        freshCurrentUser.role = partnerOldRole
        freshPartner.role = currentUserOldRole

        try await firestoreService.updateUser(freshCurrentUser)
        try await firestoreService.updateUser(freshPartner)

        try await firestoreService.markNotificationAsRead(id: notificationId)

        // Notify the partner (who requested the role change) that it was accepted
        let notification = AppNotification(
            recipientUserId: partnerId,
            senderUserId: currentUserId,
            senderName: currentUser?.displayName,
            senderProfileImageUrl: currentUser?.profileImageUrl,
            type: .roleChangeAccepted,
            title: "Role Change Accepted",
            body: "\(currentUser?.displayName ?? "Your partner") accepted your role change request"
        )
        try await firestoreService.createNotification(notification)

        // Update local state to reflect the changes immediately
        self.coupling = freshCoupling
        self.currentUser = freshCurrentUser
        self.partner = freshPartner
    }

    func declineRoleChange(couplingId: String, notificationId: String) async throws {
        guard let currentUserId = currentUser?.id else {
            throw AppError.notAuthenticated
        }

        // Fetch fresh coupling data from Firestore
        guard var freshCoupling = try await firestoreService.getCoupling(id: couplingId) else {
            throw AppError.couplingNotFound
        }

        // Determine partner ID - the partner is the one who requested the role change
        let partnerId = freshCoupling.maintainerId == currentUserId ? freshCoupling.userId : freshCoupling.maintainerId

        // Clear the pending role change
        freshCoupling.pendingRoleChange = nil
        try await firestoreService.updateCoupling(freshCoupling)

        // Notify the partner that their role change request was declined
        let notification = AppNotification(
            recipientUserId: partnerId,
            senderUserId: currentUserId,
            senderName: currentUser?.displayName,
            senderProfileImageUrl: currentUser?.profileImageUrl,
            type: .roleChangeDeclined,
            title: "Role Change Declined",
            body: "\(currentUser?.displayName ?? "Your partner") declined your role change request"
        )
        try await firestoreService.createNotification(notification)

        // Update local coupling state
        self.coupling = freshCoupling
    }

    // MARK: - Cosmos Actions

    func uploadCosmos(image: UIImage, description: String) async throws {
        guard let userId = currentUser?.id else {
            throw AppError.notAuthenticated
        }

        isLoading = true
        defer { isLoading = false }

        // Use couplingId if coupled, otherwise use userId for personal cosmos
        let cosmosOwnerId = coupling?.id ?? userId
        let hasActivePartner = coupling?.status == .active

        // Build list of all couplingIds to archive (personal + partnership)
        var couplingIdsToArchive = [userId]
        if let couplingId = coupling?.id {
            couplingIdsToArchive.append(couplingId)
        }

        // Archive any current entries from all relevant contexts
        try await firestoreService.archiveCurrentEntries(couplingIds: couplingIdsToArchive)

        var imageUrl = ""
        var localImageId: String? = nil
        let isLocalOnly = !hasActivePartner

        if hasActivePartner {
            // Upload to Firebase for users with partner
            imageUrl = try await storageService.uploadCosmosImage(image, couplingId: cosmosOwnerId)
        } else {
            // Save locally for users without partner
            let localImage = try LocalImageManager.shared.saveImage(image, userId: userId)
            localImageId = localImage.id
        }

        // Create new entry
        let entry = CosmosEntry(
            couplingId: cosmosOwnerId,
            maintainerId: userId,
            imageUrl: imageUrl,
            localImageId: localImageId,
            description: description,
            isLocalOnly: isLocalOnly
        )
        _ = try await firestoreService.createCosmosEntry(entry)

        // Reset cosmos listener with all relevant couplingIds
        setupCosmosListener(couplingIds: couplingIdsToArchive)
    }

    // MARK: - Response Actions

    func sendHeartResponse() async throws {
        guard let entryId = currentCosmosEntry?.id,
              let userId = currentUser?.id else { return }

        let response = RitualResponse(
            cosmosEntryId: entryId,
            userId: userId,
            hasHeart: true
        )
        try await firestoreService.createOrUpdateRitualResponse(response)
        hasHeartedCurrentCosmos = true

        // Notify maintainer
        if let maintainerId = currentCosmosEntry?.maintainerId {
            let senderName = currentUser?.displayName ?? "Your partner"
            let notification = AppNotification(
                recipientUserId: maintainerId,
                senderUserId: userId,
                senderName: currentUser?.displayName,
                senderProfileImageUrl: currentUser?.profileImageUrl,
                type: .ritualResponse,
                title: "Heart Received",
                body: "\(senderName) sent a heart to you!",
                relatedEntityId: entryId
            )
            try await firestoreService.createNotification(notification)
        }
    }

    func sendMessageResponse(message: String) async throws {
        guard let entryId = currentCosmosEntry?.id,
              let userId = currentUser?.id else { return }

        let response = RitualResponse(
            cosmosEntryId: entryId,
            userId: userId,
            hasHeart: hasHeartedCurrentCosmos,
            messageText: message
        )
        try await firestoreService.createOrUpdateRitualResponse(response)

        // Notify maintainer
        if let maintainerId = currentCosmosEntry?.maintainerId {
            let notification = AppNotification(
                recipientUserId: maintainerId,
                senderUserId: userId,
                senderName: currentUser?.displayName,
                senderProfileImageUrl: currentUser?.profileImageUrl,
                type: .ritualResponse,
                title: "Response",
                body: message,
                relatedEntityId: entryId
            )
            try await firestoreService.createNotification(notification)
        }
    }

    // MARK: - Alarm Actions

    func setAlarm(time: Date) async throws {
        guard var settings = currentUser?.settings,
              let userId = currentUser?.id else { return }

        settings.alarmTime = time
        settings.alarmEnabled = true

        try await firestoreService.updateUserSettings(userId: userId, settings: settings)
        alarmService.scheduleAlarm(at: time, soundId: settings.selectedSoundId)
    }

    func cancelAlarm() async throws {
        guard var settings = currentUser?.settings,
              let userId = currentUser?.id else { return }

        settings.alarmEnabled = false

        try await firestoreService.updateUserSettings(userId: userId, settings: settings)
        alarmService.cancelAllAlarms()
    }

    func snoozeAlarm() {
        alarmService.snoozeAlarm()
        currentScreen = .waiting
    }

    func dismissAlarm() {
        alarmService.dismissAlarm()
        // Skip rising screen if user has no active partner
        if coupling?.status == .active {
            currentScreen = .rising
        } else {
            // Show set alarm page for users without partner
            shouldShowSetAlarm = true
            currentScreen = .waiting
        }
    }

    func finishRising() {
        // Show set alarm page after completing rising flow
        shouldShowSetAlarm = true
        currentScreen = .waiting
        hasHeartedCurrentCosmos = false
        draftRisingMessage = ""
    }

    // MARK: - Notification Actions

    func markNotificationsAsViewed() async {
        guard var settings = currentUser?.settings,
              let userId = currentUser?.id else { return }

        settings.lastNotificationViewedAt = Date()

        do {
            try await firestoreService.updateUserSettings(userId: userId, settings: settings)
        } catch {
            print("Failed to update lastNotificationViewedAt: \(error)")
        }
    }
}

enum AppError: LocalizedError {
    case notAuthenticated
    case userAlreadyCoupled
    case couplingNotFound
    case emailMismatch
    case userNotFound
    case unknown

    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be signed in"
        case .userAlreadyCoupled:
            return "This user is already coupled with someone"
        case .couplingNotFound:
            return "Partnership not found"
        case .emailMismatch:
            return "Email does not match your account"
        case .userNotFound:
            return "No user found with this email"
        case .unknown:
            return "An unknown error occurred"
        }
    }
}
