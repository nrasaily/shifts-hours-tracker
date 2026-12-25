import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import Security
import SwiftUI
import UIKit

enum AccountFailure: LocalizedError {
    case unavailable, invalidCredential, noPresenter, randomFailure

    var errorDescription: String? {
        switch self {
        case .unavailable: return NSLocalizedString("Account services have not been configured on this build.", comment: "Account error")
        case .invalidCredential: return NSLocalizedString("The sign-in response was incomplete. Please try again.", comment: "Account error")
        case .noPresenter: return NSLocalizedString("Unable to open Google sign-in. Please try again.", comment: "Account error")
        case .randomFailure: return NSLocalizedString("Unable to securely start Apple sign-in. Please try again.", comment: "Account error")
        }
    }
}

enum AppleNonce {
    static func make() throws -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else {
            throw AccountFailure.randomFailure
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    static func hash(_ nonce: String) -> String {
        SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

@MainActor
final class AccountService: ObservableObject {
    @Published private(set) var configured = false
    @Published private(set) var user: FirebaseAuth.User?
    private var listener: AuthStateDidChangeListenerHandle?

    init() {
        guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
              let options = FirebaseOptions(contentsOfFile: path),
              options.bundleID == Bundle.main.bundleIdentifier else { return }
        if FirebaseApp.app() == nil { FirebaseApp.configure(options: options) }
        configured = FirebaseApp.app() != nil
        guard configured else { return }
        user = Auth.auth().currentUser
        listener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in self?.user = user }
        }
    }

    func refreshUser() async {
        guard configured, let current = Auth.auth().currentUser else { return }
        do {
            try await current.reload()
            user = Auth.auth().currentUser
        } catch {
            // Keep the cached session available while offline.
        }
    }

    private func requireAuth() throws -> Auth {
        guard configured else { throw AccountFailure.unavailable }
        return Auth.auth()
    }

    func emailSignIn(_ email: String, password: String, create: Bool) async throws {
        let auth = try requireAuth()
        if create {
            let result = try await auth.createUser(withEmail: email, password: password)
            try await result.user.sendEmailVerification()
        } else {
            _ = try await auth.signIn(withEmail: email, password: password)
        }
    }

    func resetPassword(_ email: String) async throws {
        try await requireAuth().sendPasswordReset(withEmail: email)
    }

    func sendVerification() async throws {
        guard let user = try requireAuth().currentUser else { throw AccountFailure.invalidCredential }
        try await user.sendEmailVerification()
    }

    func appleSignIn(_ credential: ASAuthorizationAppleIDCredential, nonce: String) async throws {
        let auth = try requireAuth()
        _ = try await auth.signIn(with: appleCredential(credential, nonce: nonce))
    }

    private func appleCredential(_ credential: ASAuthorizationAppleIDCredential, nonce: String) throws -> AuthCredential {
        guard let data = credential.identityToken, let token = String(data: data, encoding: .utf8) else {
            throw AccountFailure.invalidCredential
        }
        return OAuthProvider.appleCredential(withIDToken: token, rawNonce: nonce, fullName: credential.fullName)
    }

    private func googleCredential() async throws -> AuthCredential {
        _ = try requireAuth()
        guard let clientID = FirebaseApp.app()?.options.clientID else { throw AccountFailure.unavailable }
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              var presenter = scene.windows.first(where: \.isKeyWindow)?.rootViewController else {
            throw AccountFailure.noPresenter
        }
        while let presented = presenter.presentedViewController { presenter = presented }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        guard let token = result.user.idToken?.tokenString else { throw AccountFailure.invalidCredential }
        return GoogleAuthProvider.credential(withIDToken: token, accessToken: result.user.accessToken.tokenString)
    }

    func googleSignIn() async throws {
        let auth = try requireAuth()
        let credential = try await googleCredential()
        _ = try await auth.signIn(with: credential)
    }

    func linkApple(_ credential: ASAuthorizationAppleIDCredential, nonce: String) async throws {
        guard let user = try requireAuth().currentUser else { throw AccountFailure.invalidCredential }
        let result = try await user.link(with: appleCredential(credential, nonce: nonce))
        self.user = result.user
    }

    func linkGoogle() async throws {
        guard let user = try requireAuth().currentUser else { throw AccountFailure.invalidCredential }
        let credential = try await googleCredential()
        let result = try await user.link(with: credential)
        self.user = result.user
    }

    func linkPassword(_ password: String) async throws {
        guard let user = try requireAuth().currentUser, let email = user.email else {
            throw AccountFailure.invalidCredential
        }
        let credential = EmailAuthProvider.credential(withEmail: email, password: password)
        let result = try await user.link(with: credential)
        self.user = result.user
        try await user.sendEmailVerification()
    }

    func signOut() throws {
        try requireAuth().signOut()
        GIDSignIn.sharedInstance.signOut()
    }

    func deleteWithPassword(_ password: String) async throws {
        guard let user = try requireAuth().currentUser, let email = user.email else {
            throw AccountFailure.invalidCredential
        }
        _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password))
        try await user.delete()
    }

    func deleteWithGoogle() async throws {
        guard let user = try requireAuth().currentUser else { throw AccountFailure.invalidCredential }
        let credential = try await googleCredential()
        _ = try await user.reauthenticate(with: credential)
        try await user.delete()
        GIDSignIn.sharedInstance.signOut()
    }

    func deleteWithApple(_ credential: ASAuthorizationAppleIDCredential, nonce: String) async throws {
        let auth = try requireAuth()
        guard let user = auth.currentUser, let code = credential.authorizationCode,
              let codeString = String(data: code, encoding: .utf8) else { throw AccountFailure.invalidCredential }
        _ = try await user.reauthenticate(with: appleCredential(credential, nonce: nonce))
        try await auth.revokeToken(withAuthorizationCode: codeString)
        try await user.delete()
    }

    func handleURL(_ url: URL) {
        if configured { _ = GIDSignIn.sharedInstance.handle(url) }
    }
}
