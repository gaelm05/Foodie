//
//  PreferencesRow.swift
//  Foodie
//
//  Created by gael martinez on 12/10/26.
//


import Foundation
import Supabase

nonisolated struct PreferencesRow: Codable, Sendable {
    let userId: String
    let proteinPreferences: [String]
    let cuisinePreferences: [String]
    let diningPriorities: [String]
    let hasCompletedSetup: Bool

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case proteinPreferences = "protein_preferences"
        case cuisinePreferences = "cuisine_preferences"
        case diningPriorities = "dining_priorities"
        case hasCompletedSetup = "has_completed_setup"
    }
}

enum PreferencesService {
    /// Returns nil if the user has no row yet. Throws on network errors.
    static func fetch(userID: String) async throws -> PreferencesRow? {
        let rows: [PreferencesRow] = try await supabase
            .from("preferences")
            .select()
            .eq("user_id", value: userID)
            .execute()
            .value
        return rows.first
    }

    static func save(_ row: PreferencesRow) async throws {
        try await supabase
            .from("preferences")
            .upsert(row)
            .execute()
    }
}
