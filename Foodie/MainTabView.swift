//
//  MainTabView.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//
import SwiftUI
import SwiftData
import MapKit

struct MainTabView: View {
    let userID: String
    var onLogout: () -> Void

    var body: some View {
        TabView {
            //takes us to restaurant view
            SavedRestaurantsView(userID: userID)
                .tabItem { Label("Saved", systemImage: "bookmark.fill") }
            // reccomendations view
            RecommendationsView(userID: userID)
                .tabItem { Label("For You", systemImage: "sparkles") }
            // profile view
            ProfileView(userID: userID, onLogout: onLogout)
                .tabItem { Label("Profile", systemImage: "person.fill") }
        }
        .tint(.orange)
    }
}
//saved restaurant struct user should be able to get matched menu items from prefences
struct SavedRestaurantsView: View {
    let userID: String
    @Environment(\.modelContext) private var modelContext
    @Query private var restaurants: [SavedRestaurant]
    @State private var showingAdd = false
    @Query private var allPreferences: [UserPreferences]

    private var myProteins: Set<String> {
        Set(allPreferences.first { $0.userID == userID }?.proteinPreferences ?? [])
    }

    private func matchCount(for restaurant: SavedRestaurant) -> Int {
        restaurant.menuItems.filter { item in
            !myProteins.isDisjoint(with: item.proteinTags ?? [])
        }.count
    }

    init(userID: String) {
        self.userID = userID
        _restaurants = Query(
            filter: #Predicate<SavedRestaurant> { $0.userID == userID },
            sort: \.dateSaved,
            order: .reverse
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                if restaurants.isEmpty {
                    ContentUnavailableView(
                        "No saved restaurants",
                        systemImage: "bookmark",
                        description: Text("Tap + to save a place you want to try.")
                    )
                } else {
                    List {
                        ForEach(restaurants) { restaurant in
                            NavigationLink {
                                    RestaurantDetailView(restaurant: restaurant)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(restaurant.name).font(.headline)
                                        Spacer()
                                        if restaurant.hasVisited {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(.green)
                                        }
                                    }
                                    if !restaurant.cuisine.isEmpty {
                                        Text(restaurant.cuisine)
                                            .font(.subheadline)
                                            .foregroundStyle(.orange)
                                    }
                                    if !restaurant.address.isEmpty {
                                        Text(restaurant.address)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                    if !restaurant.notes.isEmpty {
                                        Text(restaurant.notes).font(.footnote)
                                    }
                                    let matches = matchCount(for: restaurant)
                                    if matches > 0 {
                                        Label("\(matches) \(matches == 1 ? "dish matches" : "dishes match")",
                                              systemImage: "star.fill")
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                    }
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button(restaurant.hasVisited ? "Unvisit" : "Visited") {
                                    restaurant.hasVisited.toggle()
                                    Task { await SyncService.pushAll(userID: userID, context: modelContext) }
                                }
                                .tint(.green)
                            }
                        }
                        .onDelete { offsets in
                            let ids = offsets.map { restaurants[$0].remoteID }
                            for index in offsets { modelContext.delete(restaurants[index]) }
                            Task { for id in ids { await SyncService.deleteRestaurant(remoteID: id) } }
                        }
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                           MenuScanButton(userID: userID)
                       }
            .navigationTitle("Want to Try")
            .toolbar {
                Button { showingAdd = true } label: { Image(systemName: "plus") }
            }
            .sheet(isPresented: $showingAdd) {
                AddRestaurantView(userID: userID)
            }
        }
    }
}
//adding a restaurant, the apps search function essentially
struct AddRestaurantView: View {
    let userID: String
        @Environment(\.modelContext) private var modelContext
        @Environment(\.dismiss) private var dismiss
        @StateObject private var search = PlaceSearchModel()

        @State private var query = ""
        @State private var pickedName: String?   // set once a suggestion is chosen

        @State private var name = ""
        @State private var address = ""
        @State private var cuisine = ""
        @State private var notes = ""
        @State private var latitude: Double?
        @State private var longitude: Double?
        @State private var phoneNumber: String?
        @State private var website: String?

        var body: some View {
            NavigationStack {
                Form {
                    Section("Find a restaurant") {
                        TextField("Search by name", text: $query)
                            .autocorrectionDisabled()
                            .onChange(of: query) { _, newValue in
                                if newValue == pickedName { return }
                                pickedName = nil
                                search.update(query: newValue)
                            }

                        if pickedName == nil {
                            ForEach(search.suggestions.prefix(6), id: \.self) { suggestion in
                                Button {
                                    select(suggestion)
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(suggestion.title).foregroundStyle(.primary)
                                        if !suggestion.subtitle.isEmpty {
                                            Text(suggestion.subtitle)
                                                .font(.footnote)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Section("Details") {
                        TextField("Restaurant name", text: $name)
                        TextField("Address (optional)", text: $address)
                        TextField("Cuisine (optional)", text: $cuisine)
                        TextField("Notes (optional)", text: $notes, axis: .vertical)
                            .lineLimit(3...6)
                    }
                }
                .navigationTitle("Save Restaurant")
                .navigationBarTitleDisplayMode(.inline)
                //gets user permision to use location
                .onAppear { search.requestLocation() }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let restaurant = SavedRestaurant(
                                userID: userID, name: name, address: address,
                                cuisine: cuisine, notes: notes,
                                latitude: latitude, longitude: longitude
                            )
                            restaurant.phoneNumber = phoneNumber
                            restaurant.website = website
                            modelContext.insert(restaurant)
                            Task { await SyncService.pushAll(userID: userID, context: modelContext) }
                            dismiss()
                        }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
        }

        private func select(_ suggestion: MKLocalSearchCompletion) {
            Task {
                guard let item = await search.resolve(suggestion) else { return }
                let placeName = item.name ?? suggestion.title
                pickedName = placeName          // set first so onChange ignores the next line
                query = placeName
                name = placeName
                address = item.address?.fullAddress ?? suggestion.subtitle
                latitude = item.location.coordinate.latitude
                longitude = item.location.coordinate.longitude
                phoneNumber = item.phoneNumber
                website = item.url?.absoluteString
            }
        }
    }

//profile view should be able to sign out and edit prefences
// TODO: Delete account
struct ProfileView: View {
    let userID: String
    var onLogout: () -> Void
    @State private var showingPreferences = false

    var body: some View {
        NavigationStack {
            List {
                Button("Edit Preferences") { showingPreferences = true }
                Button("Log Out", role: .destructive, action: onLogout)
            }
            .navigationTitle("Profile")
            .sheet(isPresented: $showingPreferences) {
                PreferencesView(userID: userID, isEditing: true)
            }
        }
    }
}
