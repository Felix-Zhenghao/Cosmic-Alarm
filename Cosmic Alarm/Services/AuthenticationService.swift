//
//  AuthenticationService.swift
//  Cosmic Alarm
//

import Foundation
import FirebaseAuth
import FirebaseCore
import GoogleSignIn

@MainActor
class AuthenticationService: ObservableObject {
    @Published var currentFirebaseUser: FirebaseAuth.User?
    @Published var isAuthenticated = false
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var authStateListener: AuthStateDidChangeListenerHandle?

    init() {
        setupAuthStateListener()
    }

    deinit {
        if let listener = authStateListener {
            Auth.auth().removeStateDidChangeListener(listener)
        }
    }

    private func setupAuthStateListener() {
        authStateListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.currentFirebaseUser = user
                self?.isAuthenticated = user != nil
            }
        }
    }

    func signInWithGoogle() async throws {
        isLoading = true
        errorMessage = nil

        defer { isLoading = false }

        guard let clientID = FirebaseApp.app()?.options.clientID else {
            throw AuthError.missingClientID
        }

        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config

        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            throw AuthError.missingRootViewController
        }

        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)

        guard let idToken = result.user.idToken?.tokenString else {
            throw AuthError.missingIDToken
        }

        let credential = GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: result.user.accessToken.tokenString
        )

        let authResult = try await Auth.auth().signIn(with: credential)
        self.currentFirebaseUser = authResult.user
        self.isAuthenticated = true
    }

    func signOut() throws {
        try Auth.auth().signOut()
        GIDSignIn.sharedInstance.signOut()
        currentFirebaseUser = nil
        isAuthenticated = false
    }

    var userEmail: String? {
        currentFirebaseUser?.email
    }

    var userDisplayName: String? {
        currentFirebaseUser?.displayName
    }

    var userPhotoURL: URL? {
        currentFirebaseUser?.photoURL
    }

    var userId: String? {
        currentFirebaseUser?.uid
    }
}

enum AuthError: LocalizedError {
    case missingClientID
    case missingRootViewController
    case missingIDToken
    case unknown

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            return "Firebase client ID not found"
        case .missingRootViewController:
            return "Unable to find root view controller"
        case .missingIDToken:
            return "Unable to get ID token from Google"
        case .unknown:
            return "An unknown error occurred"
        }
    }
}
