//
//  AuthService.swift
//  Foodie
//
//  Created by gael martinez on 12/10/26.
//

import Foundation
import Combine
import Supabase
//authetication services 
@MainActor
final class AuthService: ObservableObject {
    @Published var userID: String?
    @Published var isLoading = true
    @Published var isWorking = false
    @Published var errorMessage: String?

    /// Call once at launch. Restores a saved session from the Keychain.
    func restoreSession() async {
        defer { isLoading = false }
        do {
            let session = try await supabase.auth.session
            userID = session.user.id.uuidString
        } catch {
            userID = nil
        }
    }

    func signUp(email: String, password: String) async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            let response = try await supabase.auth.signUp(email: email, password: password)
            if let session = response.session {
                userID = session.user.id.uuidString
            } else {
                errorMessage = "Check your email to confirm your account."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func logIn(email: String, password: String) async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            let session = try await supabase.auth.signIn(email: email, password: password)
            userID = session.user.id.uuidString
        } catch {
            errorMessage = "Incorrect email or password."
        }
    }

    func logOut() async {
        try? await supabase.auth.signOut()
        userID = nil
    }
}
