//
//  Models.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//

import Foundation
import SwiftData


@Model
class UserPreferences {
       var userID: String
       var proteinPreferences: [String]   // Chicken, Steak, Fish, Vegetarian (diet)
       var cuisinePreferences: [String] = [] //type of food user enjoys
       var diningPriorities: [String]     // Ambiance, Price, Location, Food variety
       var hasCompletedSetup: Bool
       var updatedAt : Date

       init(userID: String, proteinPreferences: [String] = [],cuisinePreferences: [String] = [],
            diningPriorities: [String] = [], hasCompletedSetup: Bool = false) {
           self.userID = userID
           self.proteinPreferences = proteinPreferences
           self.cuisinePreferences = cuisinePreferences
           self.diningPriorities = diningPriorities
           self.hasCompletedSetup = hasCompletedSetup
           self.updatedAt = Date()
       }
   }
@Model
class SavedRestaurant {
    var userID: String
    var name: String
    var address: String
    var cuisine: String
    var notes: String
    var dateSaved: Date
    var hasVisited: Bool
    var latitude: Double?
    var longitude: Double?
    var phoneNumber: String?
    var website: String?
    @Relationship(deleteRule: .cascade, inverse: \MenuItem.restaurant)
    var menuItems: [MenuItem] = []
    var remoteID: String = UUID().uuidString.lowercased()

    init(userID: String, name: String, address: String = "", cuisine: String = "",
         notes: String = "", dateSaved: Date = Date(), hasVisited: Bool = false,
         latitude: Double? = nil, longitude: Double? = nil) {
        self.userID = userID
        self.name = name
        self.address = address
        self.cuisine = cuisine
        self.notes = notes
        self.dateSaved = dateSaved
        self.hasVisited = hasVisited
        self.latitude = latitude
        self.longitude = longitude
    }
}

@Model
class MenuItem {
    var name: String
    var price: String
    var details: String
    var proteinTags: [String]?
    var restaurant: SavedRestaurant?
    var remoteID: String = UUID().uuidString.lowercased()

    init(name: String, price: String = "", details: String = "", proteinTags: [String]? = nil) {
        self.name = name
        self.price = price
        self.details = details
        self.proteinTags = proteinTags
    }
}
