//
//  MenuScanReviewView.swift
//  Foodie
//
//  Created by gael martinez on 12/1/26.
//
import SwiftUI
import SwiftData

struct MenuScanReviewView: View {
    let userID: String
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var restaurants: [SavedRestaurant]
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
                        TextField("Restaurant Name", text: $newName)
                            .textInputAutocapitalization(.words)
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
            target = SavedRestaurant(userID: userID, name: name)
            modelContext.insert(target)
        } else if let selectedRestaurant {
            target = selectedRestaurant
        } else {
            return
        }

        for dish in dishes where dish.isSelected {
            let name = dish.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            let item = MenuItem(name: name, price: dish.price, details: dish.details)
            modelContext.insert(item)
            item.restaurant = target
        }
        dismiss()
    }
}
