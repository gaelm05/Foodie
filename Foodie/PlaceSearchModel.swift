//
//  PlaceSearchModel.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//
import MapKit
import CoreLocation
import Combine

final class PlaceSearchModel: NSObject, ObservableObject,
                              MKLocalSearchCompleterDelegate, CLLocationManagerDelegate {
    @Published var suggestions: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()
    private let locationManager = CLLocationManager()
    private var searchRegion: MKCoordinateRegion?

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .pointOfInterest
        completer.pointOfInterestFilter = MKPointOfInterestFilter(
            including: [.restaurant, .cafe, .bakery, .brewery, .foodMarket]
        )
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    // MARK: Location

    /// Call once when the search screen appears.
    func requestLocation() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.requestLocation()
        default:
            break   // denied or restricted: search still works, just unbiased
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse ||
            manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let region = MKCoordinateRegion(
            center: location.coordinate,
            latitudinalMeters: 20_000,
            longitudinalMeters: 20_000
        )
        searchRegion = region
        completer.region = region
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Ignore: search falls back to unbiased results.
    }

    // MARK: Search

    func update(query: String) {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            suggestions = []
        } else {
            completer.queryFragment = query
        }
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        suggestions = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        suggestions = []
    }

    /// Turns a tapped suggestion into a full result with name, address, and coordinates.
    func resolve(_ completion: MKLocalSearchCompletion) async -> MKMapItem? {
        let request = MKLocalSearch.Request(completion: completion)
        if let searchRegion { request.region = searchRegion }
        let response = try? await MKLocalSearch(request: request).start()
        return response?.mapItems.first
    }
}
