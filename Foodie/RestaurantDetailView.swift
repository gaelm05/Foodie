//
//  RestaurantDetailView.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//
import SwiftUI
import SwiftData

struct RestaurantDetailView: View {
    @Bindable var restaurant: SavedRestaurant
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddItem = false

    private var sortedItems: [MenuItem] {
        restaurant.menuItems.sorted { $0.name < $1.name }
    }

    private var mapsURL: URL? {
        guard let lat = restaurant.latitude, let lon = restaurant.longitude else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "ll", value: "\(lat),\(lon)"),
            URLQueryItem(name: "q", value: restaurant.name)
        ]
        return components?.url
    }

    var body: some View {
        List {
            Section {
                if !restaurant.cuisine.isEmpty {
                    Label(restaurant.cuisine, systemImage: "fork.knife")
                }
                if !restaurant.address.isEmpty {
                    Label(restaurant.address, systemImage: "mappin.and.ellipse")
                }
                if let phone = restaurant.phoneNumber,
                   let url = URL(string: "tel:" + phone.filter { $0.isNumber || $0 == "+" }) {
                    Link(destination: url) { Label(phone, systemImage: "phone") }
                }
                if let site = restaurant.website, let url = URL(string: site) {
                    Link(destination: url) { Label("Website", systemImage: "safari") }
                }
                if let mapsURL {
                    Link(destination: mapsURL) { Label("Open in Maps", systemImage: "map") }
                }
            }

            Section("About") {
                TextField("Add a description or notes", text: $restaurant.notes, axis: .vertical)
                    .lineLimit(2...8)
            }

            Section("Menu") {
                if sortedItems.isEmpty {
                    Text("No menu items yet. Tap + to add one.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(sortedItems) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(item.name).font(.headline)
                                Spacer()
                                if !item.price.isEmpty {
                                    Text(item.price).foregroundStyle(.secondary)
                                }
                            }
                            if !item.details.isEmpty {
                                Text(item.details)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete(perform: deleteItems)
                }
            }
        }
        .navigationTitle(restaurant.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button { showingAddItem = true } label: { Image(systemName: "plus") }
        }
        .sheet(isPresented: $showingAddItem) {
            AddMenuItemView(restaurant: restaurant)
        }
    }

    private func deleteItems(at offsets: IndexSet) {
        let items = sortedItems
        for index in offsets { modelContext.delete(items[index]) }
    }
}

struct AddMenuItemView: View {
    let restaurant: SavedRestaurant
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var price = ""
    @State private var details = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Dish name", text: $name)
                TextField("Price (optional)", text: $price)
                TextField("Description (optional)", text: $details, axis: .vertical)
                    .lineLimit(2...5)
            }
            .navigationTitle("Add Menu Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let item = MenuItem(name: name, price: price, details: details)
                        modelContext.insert(item)
                        item.restaurant = restaurant
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
