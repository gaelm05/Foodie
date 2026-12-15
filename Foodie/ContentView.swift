import SwiftUI
import SwiftData

struct ContentView: View {
    @StateObject private var auth = AuthService()
    @Query private var preferences: [UserPreferences]
    @Environment(\.modelContext) private var modelContext
    @State private var syncedUserID: String?


    @State private var email = ""
    @State private var password = ""
    @State private var isSignUp = false
    @State private var localError: String?

    var body: some View {
            Group {
                if auth.isLoading {
                    ProgressView()
                } else if let userID = auth.userID {
                    if syncedUserID != userID {
                        ProgressView("Loading your profile…")
                    } else if preferences.first(where: { $0.userID == userID })?.hasCompletedSetup == true {
                        MainTabView(userID: userID, onLogout: logout)
                    } else {
                        PreferencesView(userID: userID)
                    }
                } else {
                    authForm
                }
            }
            .task { await auth.restoreSession() }
            .task(id: auth.userID) {
                guard let id = auth.userID else { syncedUserID = nil; return }
                await pullPreferences(for: id)
                syncedUserID = id
                await SyncService.pull(userID: id, context: modelContext)
                await SyncService.pushAll(userID: id, context: modelContext)
            }
        }

    //authetication form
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
                    .textContentType(.oneTimeCode) //TODO: Restore .password before official release.
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if let message = localError ?? auth.errorMessage {
                            Text(message).font(.footnote).foregroundStyle(.red)
                        }

            Button(action: submit) {
                Group {
                        if auth.isWorking {
                            ProgressView().tint(.white)
                        } else {
                            Text(isSignUp ? "Create Account" : "Log In")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.orange)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            .disabled(email.isEmpty || password.isEmpty || auth.isWorking)
            .opacity(email.isEmpty || password.isEmpty ? 0.5 : 1)

            Button(isSignUp ? "Already have an account? Log in" : "Don't have an account? Sign up") {
                isSignUp.toggle()
                localError = nil
                auth.errorMessage = nil
            }
            .font(.footnote)

            Spacer()
        }
        .padding(.horizontal, 24)
    }
    //log in  submission
    private func submit() {
            let cleanEmail = email.trimmingCharacters(in: .whitespaces).lowercased()
            localError = nil

            if isSignUp {
                guard cleanEmail.contains("@"), cleanEmail.contains(".") else {
                    localError = "Enter a valid email address."
                    return
                }
                guard password.count >= 8 else {
                    localError = "Password must be at least 8 characters."
                    return
                }
            }
        Task {
                    if isSignUp {
                        await auth.signUp(email: cleanEmail, password: password)
                    } else {
                        await auth.logIn(email: cleanEmail, password: password)
                    }
                    if auth.userID != nil {
                        email = ""
                        password = ""
                    }
                }
            }
        //logging out function
        private func logout() {
                isSignUp = false
                Task { await auth.logOut() }
            }
        private func pullPreferences(for userID: String) async {
            let local = preferences.first { $0.userID == userID }

            let remote: PreferencesRow?
            do {
                remote = try await PreferencesService.fetch(userID: userID)
            } catch {
                // Offline or error: fall back to whatever is stored locally.
                return
            }

            if let remote {
                if let local {
                    local.proteinPreferences = remote.proteinPreferences
                    local.cuisinePreferences = remote.cuisinePreferences
                    local.diningPriorities = remote.diningPriorities
                    local.hasCompletedSetup = remote.hasCompletedSetup
                } else {
                    modelContext.insert(UserPreferences(
                        userID: userID,
                        proteinPreferences: remote.proteinPreferences,
                        cuisinePreferences: remote.cuisinePreferences,
                        diningPriorities: remote.diningPriorities,
                        hasCompletedSetup: remote.hasCompletedSetup
                    ))
                }
            } else if let local, local.hasCompletedSetup {
                // Finished the survey before sync existed: upload it once.
                try? await PreferencesService.save(PreferencesRow(
                    userId: userID,
                    proteinPreferences: local.proteinPreferences,
                    cuisinePreferences: local.cuisinePreferences,
                    diningPriorities: local.diningPriorities,
                    hasCompletedSetup: true
                ))
            }
        }
    
}

#Preview {
    ContentView()
        .modelContainer(for: [SavedRestaurant.self, UserPreferences.self, MenuItem.self],
                                inMemory: true)
}
