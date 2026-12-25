import AuthenticationServices
import GoogleSignInSwift
import SwiftUI

struct AccountSettingsView: View {
    @EnvironmentObject private var account: AccountService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var email = ""
    @State private var password = ""
    @State private var creating = false
    @State private var busy = false
    @State private var notice: String?
    @State private var nonce: String?
    @State private var deleting = false
    @State private var confirmSignOut = false
    @State private var linkingPassword = false
    @State private var appleLinkConsent = false

    private var cleanEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var validEmail: Bool { cleanEmail.contains("@") && cleanEmail.contains(".") }

    var body: some View {
        NavigationStack {
            Form {
                if let user = account.user {
                    Section("Account") {
                        Text(user.email ?? "Signed in")
                        if user.providerData.contains(where: { $0.providerID == "password" }) && !user.isEmailVerified {
                            Button("Send verification email") {
                                run { try await account.sendVerification(); notice = "Verification email sent." }
                            }
                        }
                        Button("Sign out") { confirmSignOut = true }
                        Button("Delete account", role: .destructive) { deleting = true }
                    }
                    Section {
                        let providers = Set(user.providerData.map(\.providerID))
                        if !providers.contains("apple.com") {
                            Toggle("I agree to link my Apple Account to this account", isOn: $appleLinkConsent)
                            appleButton(linking: true).disabled(!appleLinkConsent)
                        }
                        if !providers.contains("google.com") {
                            GoogleSignInButton {
                                run { try await account.linkGoogle(); notice = "Google sign-in linked." }
                            }.frame(height: 46)
                        }
                        if !providers.contains("password"), user.email != nil {
                            if linkingPassword {
                                SecureField("New password", text: $password).textContentType(.newPassword)
                                Button("Link email and password") {
                                    run {
                                        try await account.linkPassword(password)
                                        password = ""
                                        linkingPassword = false
                                        notice = "Email sign-in linked. Check your email for verification."
                                    }
                                }.disabled(password.count < 6)
                                Button("Cancel") { linkingPassword = false; password = "" }
                            } else {
                                Button("Add email and password") { linkingPassword = true }
                            }
                        }
                    } header: {
                        Text("Link sign-in options")
                    } footer: {
                        Text("Choose a provider to link it to this account. Your provider will share sign-in information for this purpose.")
                    }
                } else if account.configured {
                    Section(creating ? "Create an account" : "Sign in") {
                        TextField("Email address", text: $email)
                            .keyboardType(.emailAddress)
                            .textContentType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if creating {
                            SecureField("Password", text: $password).textContentType(.newPassword)
                        } else {
                            SecureField("Password", text: $password).textContentType(.password)
                        }
                        Button(creating ? "Create account" : "Sign in") {
                            run {
                                try await account.emailSignIn(cleanEmail, password: password, create: creating)
                                password = ""
                                if creating { notice = "Account created. Check your email for a verification link." }
                            }
                        }
                        .disabled(!validEmail || password.count < 6)
                        Button(creating ? "Already have an account? Sign in" : "Create an account") {
                            creating.toggle()
                            password = ""
                        }
                        if !creating {
                            Button("Reset password") {
                                run { try await account.resetPassword(cleanEmail); notice = "If this address has an account, a reset email will be sent." }
                            }.disabled(!validEmail)
                        }
                    }
                    Section("Other sign-in options") {
                        appleButton()
                        GoogleSignInButton {
                            run { try await account.googleSignIn() }
                        }
                        .frame(height: 46)
                    }
                } else {
                    Section("Account") {
                        Text("Account sign-in is not configured for this build. Shift tracking remains available on this device.")
                            .foregroundStyle(.secondary)
                    }
                }
                CloudSyncSettingsView()
                Section {
                    Text("Signing in does not upload shifts to Firebase. Your shift log stays on this device unless you enable iCloud sync.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .disabled(busy)
            .task { await account.refreshUser() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await account.refreshUser() } }
            }
            .navigationTitle("Account & iCloud")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Account", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("OK", role: .cancel) { notice = nil }
            } message: { Text(notice ?? "") }
            .confirmationDialog("Sign out of your account?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out") { do { try account.signOut() } catch { notice = error.localizedDescription } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Shift records will remain on this device.")
            }
            .sheet(isPresented: $deleting) {
                DeleteAccountView()
                    .environmentObject(account)
            }
        }
    }

    private func run(_ operation: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do { try await operation() } catch { notice = error.localizedDescription }
        }
    }

    private func appleButton(linking: Bool = false) -> some View {
        SignInWithAppleButton(.continue) { request in
            do {
                let value = try AppleNonce.make()
                nonce = value
                request.requestedScopes = [.fullName, .email]
                request.nonce = AppleNonce.hash(value)
            } catch { nonce = nil; notice = error.localizedDescription }
        } onCompletion: { result in
            guard let nonce else { return }
            self.nonce = nil
            switch result {
            case .success(let authorization):
                guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                    notice = AccountFailure.invalidCredential.localizedDescription
                    return
                }
                run {
                    if linking {
                        try await account.linkApple(credential, nonce: nonce)
                        notice = "Apple sign-in linked."
                    } else {
                        try await account.appleSignIn(credential, nonce: nonce)
                    }
                }
            case .failure(let error):
                if (error as? ASAuthorizationError)?.code != .canceled { notice = error.localizedDescription }
            }
        }
        .signInWithAppleButtonStyle(.black)
        .frame(height: 46)
        .accessibilityLabel("Continue with Apple")
    }
}

private struct DeleteAccountView: View {
    @EnvironmentObject private var account: AccountService
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var nonce: String?
    @State private var errorText: String?
    @State private var busy = false
    @State private var confirmed = false

    private var providers: Set<String> { Set(account.user?.providerData.map(\.providerID) ?? []) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("This permanently deletes your sign-in account. Shift records stored on this device or in iCloud are kept separately.")
                    Toggle("I understand this cannot be undone", isOn: $confirmed)
                }
                if providers.contains("apple.com") {
                    Section("Confirm with Apple") {
                        SignInWithAppleButton(.continue) { request in
                            do {
                                let value = try AppleNonce.make()
                                nonce = value
                                request.requestedScopes = [.fullName, .email]
                                request.nonce = AppleNonce.hash(value)
                            } catch { nonce = nil; errorText = error.localizedDescription }
                        } onCompletion: { result in
                            guard let nonce else { return }
                            self.nonce = nil
                            switch result {
                            case .success(let authorization):
                                guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
                                    errorText = AccountFailure.invalidCredential.localizedDescription
                                    return
                                }
                                perform { try await account.deleteWithApple(credential, nonce: nonce) }
                            case .failure(let error):
                                if (error as? ASAuthorizationError)?.code != .canceled { errorText = error.localizedDescription }
                            }
                        }
                        .signInWithAppleButtonStyle(.black)
                        .frame(height: 46)
                        .disabled(!confirmed)
                    }
                } else if providers.contains("google.com") {
                    Button("Confirm with Google and delete", role: .destructive) {
                        perform { try await account.deleteWithGoogle() }
                    }
                    .disabled(!confirmed || busy)
                } else if providers.contains("password") {
                    SecureField("Current password", text: $password).textContentType(.password)
                    Button("Delete account", role: .destructive) {
                        perform { try await account.deleteWithPassword(password) }
                    }
                    .disabled(!confirmed || password.isEmpty || busy)
                } else {
                    Text("This sign-in provider cannot be reauthenticated here.")
                }
            }
            .disabled(busy)
            .navigationTitle("Delete account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .alert("Couldn’t delete account", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                Button("OK", role: .cancel) { errorText = nil }
            } message: { Text(errorText ?? "") }
        }
    }

    private func perform(_ operation: @escaping @MainActor () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do { try await operation(); dismiss() } catch { errorText = error.localizedDescription }
        }
    }
}
