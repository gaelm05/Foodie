import SwiftUI
import SwiftData

struct MenuScanReviewView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var restaurants: [SavedRestaurant]
    @State private var dishes: [ScannedDish]
    @State private var selectedRestaurant: SavedRestaurant?

    init(userID: String, dishes: [ScannedDish]) {
        _dishes = State(initialValue: dishes)
        _restaurants = Query(
            filter: #Predicate<SavedRestaurant> { $0.userID == userID },
            sort: \.name
        )
    }

    private var selectedCount: Int { dishes.filter(\.isSelected).count }

    var body: some View {
        NavigationStack {
            List {
                Section("Add to") {
                    if restaurants.isEmpty {
                        Text("Save a restaurant first, then scan its menu.")
                            .foregroundStyle(.secondary)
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
                if selectedRestaurant == nil { selectedRestaurant = restaurants.first }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add \(selectedCount)") { save() }
                        .disabled(selectedCount == 0 || selectedRestaurant == nil)
                }
            }
        }
    }

    private func save() {
        guard let restaurant = selectedRestaurant else { return }
        for dish in dishes where dish.isSelected {
            let name = dish.name.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            let item = MenuItem(name: name, price: dish.price, details: dish.details)
            modelContext.insert(item)
            item.restaurant = restaurant
        }
        dismiss()
    }
}