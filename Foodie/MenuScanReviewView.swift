//
//  MenuScanReviewView.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//
import SwiftUI
import SwiftData
import MapKit
//menu scan review user can add to a saved restuarant or search for the one they are at.
struct MenuScanReviewView: View {
    let userID: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var restaurants: [SavedRestaurant]
    @StateObject private var search = PlaceSearchModel()
    @State private var placeQuery = ""
    @State private var pickedName: String?
    @State private var pickedAddress = ""
    @State private var pickedLatitude: Double?
    @State private var pickedLongitude: Double?
    @State private var pickedPhone: String?
    @State private var pickedWebsite: String?
    @State private var dishes: [ScannedDish]
    @State private var selectedRestaurant: SavedRestaurant?
    @State private var addingNew = false
    @State private var newName = ""

    init(userID: String, dishes: [ScannedDish]) {
        self.userID = userID
        _dishes = State(initialValue: dishes)
        _restaurants = Query(
            filter: #Predicate<SavedRestaurant> { $0.userID == userID },
            sort: \.name
        )
    }

    private var selectedCount: Int { dishes.filter(\.isSelected).count }

    private var canSave: Bool {
        guard selectedCount > 0 else { return false }
        if addingNew {
            return !newName.trimmingCharacters(in: .whitespaces).isEmpty
        }
        return selectedRestaurant != nil
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Add to") {
                    if !restaurants.isEmpty {
                        Picker("Destination", selection: $addingNew) {
                            Text("Saved restaurant").tag(false)
                            Text("New restaurant").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }

                    if addingNew {
                        TextField("Search for the restaurant", text: $placeQuery)
                            .autocorrectionDisabled()
                            .onChange(of: placeQuery) { _, newValue in
                                newName = newValue            // manual fallback: typed text becomes the name
                                if newValue == pickedName { return }
                                pickedName = nil
                                pickedAddress = ""
                                pickedLatitude = nil
                                pickedLongitude = nil
                                pickedPhone = nil
                                pickedWebsite = nil
                                search.update(query: newValue)
                            }

                        if pickedName == nil {
                            ForEach(search.suggestions.prefix(5), id: \.self) { suggestion in
                                Button { select(suggestion) } label: {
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
                        } else if !pickedAddress.isEmpty {
                            Label(pickedAddress, systemImage: "mappin.and.ellipse")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        Picker("Restaurant", selection: $selectedRestaurant) {
                            Text("Choose…").tag(SavedRestaurant?.none)
                            ForEach(restaurants) { restaurant in
                                Text(restaurant.name).tag(Optional(restaurant))
                            }
                        }
                    }
                }

                Section {
                    ForEach($dishes) { $dish in
                        HStack(alignment: .top, spacing: 12) {
                            Button {
                                dish.isSelected.toggle()
                            } label: {
                                Image(systemName: dish.isSelected ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(dish.isSelected ? Color.orange : Color.secondary)
                            }
                            .buttonStyle(.plain)

                            VStack(alignment: .leading, spacing: 4) {
                                TextField("Dish name", text: $dish.name).font(.headline)
                                TextField("Price", text: $dish.price)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                TextField("Description", text: $dish.details, axis: .vertical)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { dishes.remove(atOffsets: $0) }
                } header: {
                    Text("Menu items")
                } footer: {
                    Text("Uncheck junk, fix any text the scan got wrong, and swipe to remove.")
                }
            }
            .navigationTitle("Review Menu")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                search.requestLocation()
                if restaurants.isEmpty {
                    addingNew = true
                } else if selectedRestaurant == nil {
                    selectedRestaurant = restaurants.first
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(selectedCount)") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let target: SavedRestaurant
        if addingNew {
            let name = newName.trimmingCharacters(in: .whitespaces)
            target = SavedRestaurant( userID: userID, name: name, address: pickedAddress,
                                      latitude: pickedLatitude, longitude: pickedLongitude)
            target.phoneNumber = pickedPhone
            target.website = pickedWebsite
            modelContext.insert(target)
        } else if let selectedRestaurant {
            target = selectedRestaurant
        } else {
            return
        }

        for dish in dishes where dish.isSelected {
            let name = dish.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            let item = MenuItem(name: name, price: dish.price, details: dish.details,proteinTags: ProteinTagger.tags(name: name, details: dish.details))
            modelContext.insert(item)
            item.restaurant = target
        }
        Task { await SyncService.pushAll(userID: userID, context: modelContext) }
        dismiss()
    }
    private func select(_ suggestion: MKLocalSearchCompletion) {
        Task {
            guard let item = await search.resolve(suggestion) else { return }
            let placeName = item.name ?? suggestion.title
            pickedName = placeName          // set first so onChange ignores the next line
            placeQuery = placeName
            newName = placeName
            pickedAddress = item.address?.fullAddress ?? suggestion.subtitle
            pickedLatitude = item.location.coordinate.latitude
            pickedLongitude = item.location.coordinate.longitude
            pickedPhone = item.phoneNumber
            pickedWebsite = item.url?.absoluteString
        }
    }
}
