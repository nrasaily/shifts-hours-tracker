import AuthenticationServices
import FirebaseAuth
import GoogleSignInSwift
import SwiftUI

struct AccountSettingsView: View {
    @EnvironmentObject private var account: AccountService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var email = ""
    @State private var password = ""
    @State private var creating = false
    @State private var showEmail = true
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
            SheetPage(title: "Account & iCloud") {
                SummaryCard {
                    Image(systemName: "person.crop.circle.badge.checkmark")
                        .font(.system(size: 34, weight: .medium))
                        .accessibilityHidden(true)
                    Text("Your account")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Manage sign-in and choose how your shift log is stored.")
                        .font(.subheadline)
                    Label {
                        Text(LocalizedStringKey(account.user == nil ? "Signed out" : "Signed in"))
                    } icon: {
                        Image(systemName: account.user == nil ? "person.crop.circle" : "checkmark.circle")
                    }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(.white.opacity(0.16), in: Capsule())
                }
                if let user = account.user {
                    signedInCard(user)
                } else {
                    signInCard
                }
                CloudSyncSettingsView()
                Label("You can track shifts without an account. App sign-in and iCloud use separate accounts.",
                      systemImage: "lock.shield")
                    .font(.footnote)
                    .foregroundStyle(TrackerTheme.muted)
                    .padding(.horizontal, 4)
            }
            .disabled(busy)
            .task { await account.refreshUser() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await account.refreshUser() } }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .alert("Account", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("OK", role: .cancel) { notice = nil }
            } message: { Text(LocalizedStringKey(notice ?? "")) }
            .confirmationDialog("Sign out of your account?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out") { do { try account.signOut() } catch { notice = error.localizedDescription } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Shift records will remain on this device.")
            }
            .sheet(isPresented: $deleting) {
                DeleteAccountView().environmentObject(account)
            }
        }
    }

    private var signInCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Sign in", icon: "person.crop.circle")
            Note(text: "Optional. Choose a sign-in method to create or access your app account.")
            if !account.configured {
                Label("Sign-in is not configured in this build. You can still track shifts locally.",
                      systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(TrackerTheme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                showEmail.toggle()
                password = ""
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "envelope")
                    Text("Email & password").font(.headline)
                    Spacer()
                    Image(systemName: showEmail ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                }
                .padding(14)
                .frame(minHeight: 50)
                .foregroundStyle(TrackerTheme.accent)
                .background(TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 14))
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityValue(Text(LocalizedStringKey(showEmail ? "Expanded" : "Collapsed")))
            if showEmail {
                emailForm
            }
            Divider()
            appleButton()
                .disabled(!account.configured)
            GoogleSignInButton(scheme: colorScheme == .dark ? .dark : .light) {
                run { try await account.googleSignIn() }
            }
            .frame(height: 46)
            .disabled(!account.configured)
        }
        .panel()
    }

    private var emailForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            if typeSize.isAccessibilitySize {
                Toggle("Create account", isOn: $creating)
                    .tint(TrackerTheme.cobalt)
            } else {
                Picker("Email sign-in mode", selection: $creating) {
                    Text("Sign in").tag(false)
                    Text("Create account").tag(true)
                }
                .pickerStyle(.segmented)
            }
            TextField("Email address", text: $email)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .inputSurface()
            if creating {
                SecureField("Password", text: $password).textContentType(.newPassword).inputSurface()
            } else {
                SecureField("Password", text: $password).textContentType(.password).inputSurface()
            }
            Button {
                run {
                    try await account.emailSignIn(cleanEmail, password: password, create: creating)
                    password = ""
                    if creating { notice = "Account created. Check your email for a verification link." }
                }
            } label: {
                ActionLabel(title: creating ? "Create account" : "Sign in", icon: "arrow.forward", primary: true)
            }
            .buttonStyle(PressStyle())
            .disabled(!account.configured || !validEmail || password.count < 6)
            if !creating {
                Button("Reset password") {
                    run {
                        try await account.resetPassword(cleanEmail)
                        notice = "If this address has an account, a reset email will be sent."
                    }
                }
                .font(.subheadline.weight(.semibold))
                .disabled(!account.configured || !validEmail)
            }
        }
        .foregroundStyle(TrackerTheme.ink)
    }

    private func signedInCard(_ user: FirebaseAuth.User) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "Signed in", icon: "person.crop.circle.fill")
            (user.email.map { Text(verbatim: $0) } ?? Text("App account"))
                .font(.headline).foregroundStyle(TrackerTheme.ink)
                .textSelection(.enabled)
            if user.providerData.contains(where: { $0.providerID == "password" }) && !user.isEmailVerified {
                Button("Send verification email") {
                    run { try await account.sendVerification(); notice = "Verification email sent." }
                }
            }
            Button("Sign out") { confirmSignOut = true }
            Divider()
            let providers = Set(user.providerData.map(\.providerID))
            SectionTitle(title: "Link sign-in options", icon: "link")
            if !providers.contains("apple.com") {
                Toggle("I agree to link my Apple Account to this account", isOn: $appleLinkConsent)
                appleButton(linking: true).disabled(!appleLinkConsent)
            }
            if !providers.contains("google.com") {
                GoogleSignInButton(scheme: colorScheme == .dark ? .dark : .light) {
                    run { try await account.linkGoogle(); notice = "Google sign-in linked." }
                }.frame(height: 46)
            }
            if !providers.contains("password"), user.email != nil {
                if linkingPassword {
                    SecureField("New password", text: $password).textContentType(.newPassword).inputSurface()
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
            Note(text: "Linking shares sign-in information with the selected provider.")
            Divider()
            Button("Delete account", role: .destructive) { deleting = true }
        }
        .foregroundStyle(TrackerTheme.ink)
        .panel()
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
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: 46)
        .accessibilityLabel("Continue with Apple")
    }
}

struct AccountSettingsView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            AccountSettingsView().environmentObject(AccountService()).preferredColorScheme(.light)
                .previewDisplayName("Light")
            AccountSettingsView().environmentObject(AccountService()).preferredColorScheme(.dark)
                .previewDisplayName("Dark")
            AccountSettingsView().environmentObject(AccountService())
                .environment(\.locale, Locale(identifier: "es"))
                .preferredColorScheme(.light)
                .previewDisplayName("Spanish")
            AccountSettingsView().environmentObject(AccountService())
                .environment(\.locale, Locale(identifier: "ar"))
                .environment(\.layoutDirection, .rightToLeft)
                .previewDisplayName("Arabic")
        }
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
