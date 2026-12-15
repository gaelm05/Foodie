//
//  FoodieApp.swift
//  Foodie
//
//  Created by gael martinez on 11/11/26.
//

import SwiftUI
import SwiftData
//Foodie app layout 
@main
struct FoodieApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            SavedRestaurant.self,
            UserPreferences.self,
            MenuItem.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
