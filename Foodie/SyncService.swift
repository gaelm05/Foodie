//
//  SyncService.swift
//  Foodie
//
//  Created by gael martinez on 12/14/26.
//

import Foundation
import SwiftData
import Supabase
//used to ensure syncing of data from app to database
nonisolated struct RestaurantRow: Codable, Sendable {
    let id: String
    let userId: String
    let name: String
    let address: String
    let cuisine: String
    let notes: String
    let dateSaved: Date
    let hasVisited: Bool
    let latitude: Double?
    let longitude: Double?
    let phoneNumber: String?
    let website: String?

    enum CodingKeys: String, CodingKey {
        case id, name, address, cuisine, notes, latitude, longitude, website
        case userId = "user_id"
        case dateSaved = "date_saved"
        case hasVisited = "has_visited"
        case phoneNumber = "phone_number"
    }
}

nonisolated struct MenuItemRecord: Codable, Sendable {
    let id: String
    let restaurantId: String
    let name: String
    let price: String
    let details: String
    let proteinTags: [String]?

    enum CodingKeys: String, CodingKey {
        case id, name, price, details
        case restaurantId = "restaurant_id"
        case proteinTags = "protein_tags"
    }
}

@MainActor
enum SyncService {
    private static func localRestaurants(userID: String, context: ModelContext) -> [SavedRestaurant] {
        let descriptor = FetchDescriptor<SavedRestaurant>(
            predicate: #Predicate { $0.userID == userID }
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Uploads everything this user has locally. Safe to call repeatedly.
    static func pushAll(userID: String, context: ModelContext) async {
        let restaurants = localRestaurants(userID: userID, context: context)

        let restaurantRows = restaurants.map { r in
            RestaurantRow(
                id: r.remoteID, userId: userID, name: r.name, address: r.address,
                cuisine: r.cuisine, notes: r.notes, dateSaved: r.dateSaved,
                hasVisited: r.hasVisited, latitude: r.latitude, longitude: r.longitude,
                phoneNumber: r.phoneNumber, website: r.website
            )
        }
        let itemRows = restaurants.flatMap { r in
            r.menuItems.map { item in
                MenuItemRecord(
                    id: item.remoteID, restaurantId: r.remoteID, name: item.name,
                    price: item.price, details: item.details, proteinTags: item.proteinTags
                )
            }
        }

        do {
            // Restaurants first, because menu items point at them.
            if !restaurantRows.isEmpty {
                try await supabase.from("saved_restaurants").upsert(restaurantRows).execute()
            }
            if !itemRows.isEmpty {
                try await supabase.from("menu_items").upsert(itemRows).execute()
            }
        } catch {
            print("Sync push failed:", error)
        }
    }

    /// Downloads anything on the server that this phone doesn't have yet.
    static func pull(userID: String, context: ModelContext) async {
        do {
            let remoteRestaurants: [RestaurantRow] = try await supabase
                .from("saved_restaurants").select()
                .eq("user_id", value: userID)
                .execute().value
            let remoteItems: [MenuItemRecord] = try await supabase
                .from("menu_items").select()
                .execute().value   // security rules already limit this to the user's own dishes

            let local = localRestaurants(userID: userID, context: context)
            var byRemoteID = Dictionary(local.map { ($0.remoteID.lowercased(), $0) },
                                        uniquingKeysWith: { first, _ in first })
            let knownItemIDs = Set(local.flatMap { $0.menuItems.map { $0.remoteID.lowercased() } })

            for row in remoteRestaurants where byRemoteID[row.id.lowercased()] == nil {
                let r = SavedRestaurant(
                    userID: userID, name: row.name, address: row.address,
                    cuisine: row.cuisine, notes: row.notes, dateSaved: row.dateSaved,
                    hasVisited: row.hasVisited, latitude: row.latitude, longitude: row.longitude
                )
                r.remoteID = row.id.lowercased()
                r.phoneNumber = row.phoneNumber
                r.website = row.website
                context.insert(r)
                byRemoteID[row.id.lowercased()] = r
            }

            for row in remoteItems where !knownItemIDs.contains(row.id.lowercased()) {
                guard let parent = byRemoteID[row.restaurantId.lowercased()] else { continue }
                let item = MenuItem(name: row.name, price: row.price,
                                    details: row.details, proteinTags: row.proteinTags)
                item.remoteID = row.id.lowercased()
                context.insert(item)
                item.restaurant = parent
            }
        } catch {
            print("Sync pull failed:", error)
        }
    }

    static func deleteRestaurant(remoteID: String) async {
        do {
            // Menu items are removed by the database (on delete cascade).
            try await supabase.from("saved_restaurants").delete().eq("id", value: remoteID).execute()
        } catch { print("Delete restaurant failed:", error) }
    }

    static func deleteMenuItem(remoteID: String) async {
        do {
            try await supabase.from("menu_items").delete().eq("id", value: remoteID).execute()
        } catch { print("Delete menu item failed:", error) }
    }
}

