import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var preferences: [UserPreferences]

    // Remembers who is logged in across app launches
    @AppStorage("currentUserID") private var currentUserID = ""

    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var errorMessage: String?

    private var currentPreferences: UserPreferences? {
        preferences.first { $0.userID == currentUserID }
    }

    var body: some View {
        if currentUserID.isEmpty {
            authForm
        } else if currentPreferences?.hasCompletedSetup == true {
            MainTabView(userID: currentUserID, onLogout: logout)
        } else {
            PreferencesView(userID: currentUserID)
        }
    }

    private var authForm: some View {
        VStack(spacing: 20) {
            Spacer()

            Image(systemName: "fork.knife.circle.fill")
                .resizable().scaledToFit()
                .frame(width: 90, height: 90)
                .foregroundStyle(.orange)

            Text("Foodie").font(.largeTitle.bold())

            VStack(spacing: 14) {
                TextField("Email", text: $email)
                    .textContentType(.emailAddress)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                SecureField("Password", text: $password)
                    .textContentType(isSignUp ? .newPassword : .password)
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if let errorMessage {
                Text(errorMessage).font(.footnote).foregroundStyle(.red)
            }

            Button(action: isSignUp ? signUp : logIn) {
                Text(isSignUp ? "Create Account" : "Log In")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .disabled(email.isEmpty || password.isEmpty)
            .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)

            Button(isSignUp ? "Already have an account? Log in" : "Don't have an account? Sign up") {
                isSignUp.toggle()
                errorMessage = nil
            }
            .font(.footnote)

            Spacer()
        }
        .padding(.horizontal, 24)
    }

    private func findAccount(email: String) -> UserAccount? {
        let descriptor = FetchDescriptor<UserAccount>(
            predicate: #Predicate { $0.email == email }
        )
        return try? modelContext.fetch(descriptor).first
    }

    private func signUp() {
        let cleanEmail = email.trimmingCharacters(in: .whitespaces).lowercased()

        guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
            errorMessage = "Enter a valid email address."
            return
        }
        guard password.count >= 8 else {
            errorMessage = "Password must be at least 8 characters."
            return
        }
        guard findAccount(email: cleanEmail) == nil else {
            errorMessage = "An account with that email already exists."
            return
        }

        let salt = PasswordHasher.makeSalt()
        let account = UserAccount(
            email: cleanEmail,
            passwordHash: PasswordHasher.hash(password, salt: salt),
            salt: salt
        )
        modelContext.insert(account)
        startSession(for: cleanEmail)
    }

    private func logIn() {
        let cleanEmail = email.trimmingCharacters(in: .whitespaces).lowercased()

        guard let account = findAccount(email: cleanEmail),
              PasswordHasher.hash(password, salt: account.salt) == account.passwordHash
        else {
            errorMessage = "Incorrect email or password."
            return
        }
        startSession(for: cleanEmail)
    }

    private func startSession(for userEmail: String) {
        errorMessage = nil
        password = ""
        email = ""
        withAnimation { currentUserID = userEmail }
    }

    private func logout() {
        withAnimation { currentUserID = "" }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [UserAccount.self, SavedRestaurant.self, UserPreferences.self],
                        inMemory: true)
}
