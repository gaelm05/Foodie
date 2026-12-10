//
//  PreferencesView.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//
import SwiftUI
import SwiftData

struct PreferencesView: View {
    let userID: String
    var isEditing = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allPreferences: [UserPreferences]

    @State private var step = 0
    @State private var proteins: Set<String> = []
    @State private var cuisines: Set<String> = []
    @State private var priorities: Set<String> = []

    private let proteinOptions = [
        (emoji: "🍗", title: "Chicken"),
        (emoji: "🥩", title: "Steak"),
        (emoji: "🐟", title: "Fish"),
        (emoji: "🥦", title: "Vegetarian")
    ]
    
    private let cuisineOptions = [
        (emoji: "🥐", title: "French"),
        (emoji: "🍝", title: "Italian"),
        (emoji: "🌮", title: "Mexican"),
        (emoji: "🍔", title: "American"),
        (emoji: "🥡", title: "Chinese"),
        (emoji: "🍣", title: "Japanese")
    ]
    
    private let priorityOptions = [
        (emoji: "✨", title: "Ambiance"),
        (emoji: "💵", title: "Price"),
        (emoji: "📍", title: "Location"),
        (emoji: "🍽️", title: "Food variety")
    ]

    private var isLastStep: Bool { step == 2 }
    private var currentSelectionIsEmpty: Bool {
        switch step {
        case 0: proteins.isEmpty
        case 1: cuisines.isEmpty
        default: priorities.isEmpty
        }
    }

    private var title: String {
        switch step {
        case 0: "What do you like to eat?"
        case 1: "Which cuisines do you enjoy?"
        default: "What matters most when dining out?"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ProgressView(value: Double(step + 1), total: 3)
                .tint(.orange)

            Text("Question \(step + 1) of 3")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Text(title)
                .font(.title.bold())
                .fixedSize(horizontal: false, vertical: true)

            Text("Pick all that apply.")
                .foregroundStyle(.secondary)

            VStack(spacing: 12) {
                switch step {
                case 0:
                    ForEach(proteinOptions, id: \.title) { option in
                        OptionRow(emoji: option.emoji, title: option.title,
                                  isSelected: proteins.contains(option.title)) {
                            toggle(option.title, in: &proteins)
                        }
                    }
                case 1:
                    ForEach(cuisineOptions, id: \.title) { option in
                        OptionRow(emoji: option.emoji, title: option.title,
                                  isSelected: cuisines.contains(option.title)) {
                            toggle(option.title, in: &cuisines)
                        }
                    }
                default:
                    ForEach(priorityOptions, id: \.title) { option in
                        OptionRow(emoji: option.emoji, title: option.title,
                                  isSelected: priorities.contains(option.title)) {
                            toggle(option.title, in: &priorities)
                        }
                    }
                }
            }

            Spacer()

            HStack(spacing: 12) {
                if step > 0 {
                    Button("Back") { withAnimation { step -= 1 } }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                Button(isLastStep ? "Finish" : "Next") {
                    if isLastStep { save() } else { withAnimation { step += 1 } }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(.orange)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .disabled(currentSelectionIsEmpty)
                .opacity(currentSelectionIsEmpty ? 0.5 : 1)
            }
        }
        .padding(24)
        //allows user to back out of needed
        .overlay(alignment: .topTrailing) {
            if isEditing {
                Button("Cancel") { dismiss() }
                    .padding(.trailing, 24)
                    .padding(.top, 8)
            }
        }
        //makes sure a users answer appear
        .onAppear {
            if let existing = allPreferences.first(where: { $0.userID == userID }) {
                proteins = Set(existing.proteinPreferences)
                cuisines = Set(existing.cuisinePreferences)
                priorities = Set(existing.diningPriorities)
            }
        }
    }

    private func toggle(_ value: String, in set: inout Set<String>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }

    private func save() {
        if let existing = allPreferences.first(where: { $0.userID == userID }) {
                existing.proteinPreferences = Array(proteins)
                existing.cuisinePreferences = Array(cuisines)
                existing.diningPriorities = Array(priorities)
                existing.hasCompletedSetup = true
                existing.updatedAt = Date()
            } else {
                modelContext.insert(UserPreferences(
                    userID: userID,
                    proteinPreferences: Array(proteins),
                    cuisinePreferences: Array(cuisines),
                    diningPriorities: Array(priorities),
                    hasCompletedSetup: true
                ))

            }
        
        let row = PreferencesRow(
            userId: userID,
            proteinPreferences: Array(proteins),
            cuisinePreferences: Array(cuisines),
            diningPriorities: Array(priorities),
            hasCompletedSetup: true
        )
        Task {
            do {
                try await PreferencesService.save(row)
                print("Preferences uploaded for", userID)
            } catch {
                print("Preferences upload failed:", error)
            }
        }

            if isEditing { dismiss() }
        }
}

private struct OptionRow: View {
    let emoji: String
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text(emoji).font(.title)
                Text(title).font(.headline).foregroundStyle(.primary)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.orange : Color.secondary)
            }
            .padding()
            .background(isSelected ? Color.orange.opacity(0.15) : Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}
