//
//  ProteinTagger.swift
//  Foodie
//
//  Created by gael martinez on 12/3/26.
//
import Foundation

enum ProteinTagger {
    static let allTags = ["Chicken", "Steak", "Fish", "Vegetarian"]

    private static let chicken = ["chicken", "pollo", "wings", "tenders", "nuggets",
                                  "poultry", "drumstick"]
    private static let steak = ["steak", "beef", "ribeye", "sirloin", "filet mignon",
                                "tenderloin", "brisket", "short rib", "prime rib",
                                "carne asada", "bistec", "burger", "cheeseburger",
                                "hamburger", "flank", "skirt", "t bone", "porterhouse",
                                "wagyu"]
    private static let fish = ["fish", "salmon", "tuna", "shrimp", "prawn", "cod",
                               "halibut", "tilapia", "seafood", "lobster", "crab",
                               "scallop", "sushi", "sashimi", "calamari", "mahi",
                               "snapper", "trout", "bass", "ceviche", "oyster", "clam",
                               "mussel", "swordfish", "catfish", "octopus", "squid",
                               "eel", "branzino", "sole", "haddock", "poke"]
    // Meats that aren't survey options, but still rule out "Vegetarian".
    private static let otherMeat = ["pork", "bacon", "ham", "lamb", "sausage", "pepperoni",
                                    "turkey", "duck", "prosciutto", "chorizo", "salami",
                                    "veal", "carnitas", "pastrami", "goat", "meatball",
                                    "meat", "ribs", "hot dog"]
    private static let vegLabels = ["vegetarian", "vegan", "meatless", "plant based"]
    private static let vegHints = ["veggie", "vegetable", "tofu", "falafel", "hummus",
                                   "paneer", "tempeh", "portobello", "eggplant",
                                   "margherita", "mushroom", "quinoa", "garden"]

    static func tags(name: String, details: String = "") -> [String] {
        let raw = (name + " " + details).lowercased()
        let cleaned = String(raw.map { $0.isLetter ? $0 : " " })
        let words = " " + cleaned.split(separator: " ").joined(separator: " ") + " "

        func has(_ keywords: [String]) -> Bool {
            keywords.contains { words.contains(" \($0) ") || words.contains(" \($0)s ") }
        }

        // An explicit label like "Vegan" or "(V)" wins over everything else.
        if has(vegLabels) || raw.contains("(v)") || raw.contains("(vg)") {
            return ["Vegetarian"]
        }

        var result: [String] = []
        if has(chicken) { result.append("Chicken") }
        if has(steak) { result.append("Steak") }
        if has(fish) { result.append("Fish") }

        // Only guess "Vegetarian" when there's a veggie hint and no meat word at all.
        if result.isEmpty && !has(otherMeat) && has(vegHints) {
            result.append("Vegetarian")
        }
        return result
    }
}
