//
//  Coupling.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseFirestore

enum CouplingStatus: String, Codable {
    case pending
    case active
    case uncoupled
}

struct Coupling: Identifiable, Codable {
    @DocumentID var id: String?
    var maintainerId: String
    var userId: String
    var status: CouplingStatus
    var initiatedBy: String
    var inviteeEmail: String
    var pendingRoleChange: String?
    var coupledAt: Date?
    var uncoupledAt: Date?
    var createdAt: Date

    init(
        id: String? = nil,
        maintainerId: String,
        userId: String,
        status: CouplingStatus = .pending,
        initiatedBy: String,
        inviteeEmail: String,
        pendingRoleChange: String? = nil,
        coupledAt: Date? = nil,
        uncoupledAt: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.maintainerId = maintainerId
        self.userId = userId
        self.status = status
        self.initiatedBy = initiatedBy
        self.inviteeEmail = inviteeEmail
        self.pendingRoleChange = pendingRoleChange
        self.coupledAt = coupledAt
        self.uncoupledAt = uncoupledAt
        self.createdAt = createdAt
    }
}
