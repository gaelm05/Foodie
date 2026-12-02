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
    @State private var priorities: Set<String> = []

    private let proteinOptions = [
        (emoji: "🍗", title: "Chicken"),
        (emoji: "🥩", title: "Steak"),
        (emoji: "🐟", title: "Fish"),
        (emoji: "🥦", title: "Vegetarian")
    ]

    private let priorityOptions = [
        (emoji: "✨", title: "Ambiance"),
        (emoji: "💵", title: "Price"),
        (emoji: "📍", title: "Location"),
        (emoji: "🍽️", title: "Food variety")
    ]

    private var isLastStep: Bool { step == 1 }
    private var currentSelectionIsEmpty: Bool {
        step == 0 ? proteins.isEmpty : priorities.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ProgressView(value: Double(step + 1), total: 2)
                .tint(.orange)

            Text("Question \(step + 1) of 2")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Text(step == 0 ? "What do you like to eat?" : "What matters most when dining out?")
                .font(.title.bold())

            Text("Pick all that apply.")
                .foregroundStyle(.secondary)

            VStack(spacing: 12) {
                if step == 0 {
                    ForEach(proteinOptions, id: \.title) { option in
                        OptionRow(emoji: option.emoji, title: option.title,
                                  isSelected: proteins.contains(option.title)) {
                            toggle(option.title, in: &proteins)
                        }
                    }
                } else {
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
                existing.diningPriorities = Array(priorities)
                existing.hasCompletedSetup = true
                existing.updatedAt = Date()
            } else {
                modelContext.insert(UserPreferences(
                    userID: userID,
                    proteinPreferences: Array(proteins),
                    diningPriorities: Array(priorities),
                    hasCompletedSetup: true
                ))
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
