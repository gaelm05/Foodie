//
//  RecommendationsView.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//


import SwiftUI
import SwiftData
import CoreLocation

struct RecommendationsView: View {
    let userID: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.openURL) private var openURL
    @Query private var allPreferences: [UserPreferences]
    @Query private var saved: [SavedRestaurant]
    @StateObject private var model = RecommendationsModel()

    init(userID: String) {
        self.userID = userID
        _saved = Query(filter: #Predicate<SavedRestaurant> { $0.userID == userID })
    }

    private var prefs: UserPreferences? {
        allPreferences.first { $0.userID == userID }
    }

    /// Changes when location or survey answers change, which re-runs the search.
    private var reloadKey: String {
        let lat = model.userLocation?.coordinate.latitude ?? 0
        let lon = model.userLocation?.coordinate.longitude ?? 0
        let proteins = prefs?.proteinPreferences.sorted().joined(separator: ",") ?? ""
        let priorities = prefs?.diningPriorities.sorted().joined(separator: ",") ?? ""
        return "\(lat),\(lon)|\(proteins)|\(priorities)"
    }

    var body: some View {
        NavigationStack {
            Group {
                switch model.state {
                case .idle:
                    ProgressView("Getting your location…")
                case .loading:
                    ProgressView("Finding places near you…")
                case .needsPermission:
                    ContentUnavailableView {
                        Label("Location is off", systemImage: "location.slash")
                    } description: {
                        Text("Turn on location access to see restaurants near you.")
                    } actions: {
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        }
                    }
                case .empty:
                    ContentUnavailableView(
                        "Nothing found nearby",
                        systemImage: "fork.knife",
                        description: Text("Try again from a different location.")
                    )
                case .loaded(let recommendations):
                    list(recommendations)
                }
            }
            .navigationTitle("For You")
            .toolbar {
                Button { Task { await reload() } } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .onAppear {
                if model.userLocation == nil { model.requestLocation() }
            }
            .task(id: reloadKey) { await reload() }
        }
    }

    private func list(_ recommendations: [Recommendation]) -> some View {
        List {
            if let prefs, !prefs.proteinPreferences.isEmpty {
                Section {
                    EmptyView()
                } footer: {
                    Text("Based on your taste (\(prefs.proteinPreferences.sorted().joined(separator: ", "))) and what's near you.")
                }
            }

            ForEach(recommendations) { rec in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rec.name).font(.headline)

                        Text(Measurement(value: rec.distanceMeters, unit: UnitLength.meters)
                            .formatted(.measurement(width: .abbreviated, usage: .road)))
                            .font(.subheadline)
                            .foregroundStyle(.orange)

                        if !rec.matchedProteins.isEmpty {
                            Text("Matches: \(rec.matchedProteins.joined(separator: ", "))")
                                .font(.footnote)
                        }
                        if !rec.address.isEmpty {
                            Text(rec.address)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button { save(rec) } label: {
                        Image(systemName: isSaved(rec) ? "bookmark.fill" : "bookmark")
                            .foregroundStyle(.orange)
                            .font(.title3)
                    }
                    .buttonStyle(.borderless)
                    .disabled(isSaved(rec))
                }
                .padding(.vertical, 2)
            }
        }
        .refreshable { await reload() }
    }

    private func reload() async {
        guard model.userLocation != nil, let prefs else { return }
        await model.load(proteins: prefs.proteinPreferences,
                         priorities: prefs.diningPriorities)
    }

    private func isSaved(_ rec: Recommendation) -> Bool {
        saved.contains { $0.name.lowercased() == rec.name.lowercased() }
    }

    private func save(_ rec: Recommendation) {
        let restaurant = SavedRestaurant(
            userID: userID, name: rec.name, address: rec.address,
            latitude: rec.latitude, longitude: rec.longitude
        )
        restaurant.phoneNumber = rec.phone
        restaurant.website = rec.website
        modelContext.insert(restaurant)
    }
}
