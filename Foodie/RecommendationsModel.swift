//
//  RecommendationsModel.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//
import MapKit
import CoreLocation
import Combine

struct Recommendation: Identifiable {
    let id: String
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
    let phone: String?
    let website: String?
    let distanceMeters: Double
    let matchedProteins: [String]
    let matchedCuisines: [String] 
    let score: Double
}

private struct RawPlace: Sendable {
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double
    let phone: String?
    let website: String?
    let tag: String          // protein name, or "General"
}

@MainActor
final class RecommendationsModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum LoadState {
        case idle, needsPermission, loading, empty
        case loaded([Recommendation])
    }

    @Published var state: LoadState = .idle
    @Published var userLocation: CLLocation?

    private let locationManager = CLLocationManager()
    //prefences of search categories
    private let proteinQueries: [String: String] = [
        "Chicken": "chicken restaurant",
        "Steak": "steakhouse",
        "Fish": "seafood restaurant",
        "Vegetarian": "vegetarian restaurant"
    ]
    
    private let cuisineQueries: [String: String] = [
        "French": "french restaurant",
        "Italian": "italian restaurant",
        "Mexican": "mexican restaurant",
        "American": "american restaurant",
        "Chinese": "chinese restaurant",
        "Japanese": "japanese restaurant"
    ]

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    // MARK: Location

    func requestLocation() {
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else {
            handle(locationManager.authorizationStatus)
        }
    }

    private func handle(_ status: CLAuthorizationStatus) {
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        case .denied, .restricted:
            state = .needsPermission
        default:
            break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.handle(status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.userLocation = location }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    // MARK: Recommendations

    func load(proteins: [String],cuisines: [String], priorities: [String]) async {
        guard let location = userLocation else { return }
        state = .loading

        let region = MKCoordinateRegion(center: location.coordinate,
                                        latitudinalMeters: 8000,
                                        longitudinalMeters: 8000)

        var jobs: [(tag: String, query: String)] = proteins.compactMap { protein in
            proteinQueries[protein].map { (protein, $0) }
        }
        jobs += cuisines.compactMap { cuisine in
            cuisineQueries[cuisine].map { (cuisine, $0) }
        }
        jobs.append(("General", "restaurants"))

        let raw = await withTaskGroup(of: [RawPlace].self) { group in
            for job in jobs {
                group.addTask {
                    await Self.search(query: job.query, tag: job.tag, region: region)
                }
            }
            var all: [RawPlace] = []
            for await places in group { all += places }
            return all
        }

        // Merge the same place found by different searches.
        let grouped = Dictionary(grouping: raw) { place in
            "\(place.name.lowercased())|\(String(format: "%.3f", place.latitude))|\(String(format: "%.3f", place.longitude))"
        }

        let wantsLocation = priorities.contains("Location")
        let wantsVariety = priorities.contains("Food variety")

        let results: [Recommendation] = grouped.compactMap { (key, group) -> Recommendation? in
            guard let first = group.first else { return nil }
            let tags = Set(group.map(\.tag))
            let matched = tags.intersection(proteinQueries.keys).sorted()
            let matchedCuisines = tags.intersection(cuisineQueries.keys).sorted()
            // The filter: when cuisines are chosen, drop places no cuisine search found.
            if !cuisines.isEmpty && matchedCuisines.isEmpty { return nil }
            let distance = CLLocation(latitude: first.latitude, longitude: first.longitude)
                .distance(from: location)
            let proximity = max(0, 1 - distance / 8000)   // 1 = right here, 0 = 8 km+

            var score = Double(matched.count) * 2 + proximity * (wantsLocation ? 3 : 1)
            score += Double(matchedCuisines.count) * 2  // if double cuisine is found as a match.
            if wantsVariety { score += Double(max(0, matched.count - 1)) }

            return Recommendation(
                id: key, name: first.name, address: first.address,
                latitude: first.latitude, longitude: first.longitude,
                phone: group.compactMap(\.phone).first,
                website: group.compactMap(\.website).first,
                distanceMeters: distance, matchedProteins: matched, matchedCuisines: matchedCuisines, score: score
            )
        }
        .sorted { $0.score > $1.score }

        state = results.isEmpty ? .empty : .loaded(Array(results.prefix(25)))
    }

    private nonisolated static func search(query: String, tag: String,
                                           region: MKCoordinateRegion) async -> [RawPlace] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = region

        do {
            let response = try await MKLocalSearch(request: request).start()
            print("Search '\(query)' returned \(response.mapItems.count) items")
            return response.mapItems.map { item in
                RawPlace(
                    name: item.name ?? "Unknown",
                    address: item.address?.fullAddress ?? "",
                    latitude: item.location.coordinate.latitude,
                    longitude: item.location.coordinate.longitude,
                    phone: item.phoneNumber,
                    website: item.url?.absoluteString,
                    tag: tag
                )
            }
        } catch {
            print("Search '\(query)' failed: \(error)")
            return []
        }
    }
}
