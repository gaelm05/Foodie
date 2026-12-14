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
    @Query private var allPreferences: [UserPreferences]
    @State private var onlyMatches = false
    @State private var editingItem: MenuItem?
    
    //private variables
    private var sortedItems: [MenuItem] {
        let sorted = restaurant.menuItems.sorted {
            let a = isMatch($0), b = isMatch($1)
            if a != b { return a }          // matches first
            return $0.name < $1.name
        }
        return onlyMatches ? sorted.filter(isMatch) : sorted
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
    
    private var myProteins: Set<String> {
        Set(allPreferences.first { $0.userID == restaurant.userID }?.proteinPreferences ?? [])
    }

    private func isMatch(_ item: MenuItem) -> Bool {
        !myProteins.isDisjoint(with: item.proteinTags ?? [])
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
                if !myProteins.isEmpty && !restaurant.menuItems.isEmpty {
                    Toggle("Only dishes I'd like", isOn: $onlyMatches)
                        .tint(.orange)
                }

                if sortedItems.isEmpty {
                    Text(onlyMatches ? "No dishes match your picks."
                                     : "No menu items yet. Tap + to add one.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(sortedItems) { item in
                        MenuItemRow(item: item, isMatch: isMatch(item), myProteins: myProteins) {
                            editingItem = item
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
        .sheet(item: $editingItem) { TagEditorView(item: $0) }
        .task {
            for item in restaurant.menuItems where item.proteinTags == nil {
                item.proteinTags = ProteinTagger.tags(name: item.name, details: item.details)
            }
        }
        .onDisappear {
                    Task { await SyncService.pushAll(userID: restaurant.userID, context: modelContext) }
                }
    }

    private func deleteItems(at offsets: IndexSet) {
        let items = sortedItems
        let ids = offsets.map { items[$0].remoteID }
        for index in offsets { modelContext.delete(items[index]) }
        Task { for id in ids { await SyncService.deleteMenuItem(remoteID: id) } }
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
                        let item = MenuItem(name: name, price: price, details: details,proteinTags: ProteinTagger.tags(name: name, details: details))
                        modelContext.insert(item)
                        item.restaurant = restaurant
                        Task { await SyncService.pushAll(userID: restaurant.userID, context: modelContext) }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

private struct MenuItemRow: View {
    let item: MenuItem
    let isMatch: Bool
    let myProteins: Set<String>
    let onEditTags: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.name).font(.headline)
                if isMatch {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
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
            Button(action: onEditTags) {
                HStack(spacing: 6) {
                    ForEach(item.proteinTags ?? [], id: \.self) { tag in
                        let selected = myProteins.contains(tag)
                        Text(tag)
                            .font(.caption2.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(selected ? Color.orange : Color(.tertiarySystemFill),
                                        in: Capsule())
                            .foregroundStyle(selected ? Color.white : Color.primary)
                    }
                    if (item.proteinTags ?? []).isEmpty {
                        Label("Add tag", systemImage: "tag")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.borderless)
        }
    }
}

struct TagEditorView: View {
    let item: MenuItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(ProteinTagger.allTags, id: \.self) { tag in
                    Button { toggle(tag) } label: {
                        HStack {
                            Text(tag).foregroundStyle(.primary)
                            Spacer()
                            if (item.proteinTags ?? []).contains(tag) {
                                Image(systemName: "checkmark").foregroundStyle(.orange)
                            }
                        }
                    }
                }
            }
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func toggle(_ tag: String) {
        var tags = item.proteinTags ?? []
        if let index = tags.firstIndex(of: tag) {
            tags.remove(at: index)
        } else {
            tags.append(tag)
        }
        item.proteinTags = tags
    }
}
