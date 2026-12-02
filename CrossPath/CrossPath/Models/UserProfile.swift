//
//  UserProfile.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

nonisolated struct UserProfile: Identifiable, Codable, Equatable, Sendable {

    var id: UUID = UUID()
    var name: String = ""
    var profession: String = ""
    var bio: String = ""
    var interests: [String] = []
    var intents: [ConnectionIntent] = [.professional]
    var availability: UserAvailability? = nil

    var initials: String {
        name
            .split(separator: " ")
            .prefix(2)
            .compactMap(\.first)
            .map(String.init)
            .joined()
            .uppercased()
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    
    var currentAvailability: UserAvailability {
        availability ?? UserAvailability(status: .busy)
    }
}
