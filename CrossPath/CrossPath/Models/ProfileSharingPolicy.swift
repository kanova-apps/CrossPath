import Foundation

nonisolated enum ProfileSharingField: String, CaseIterable, Sendable {
    case profession
    case bio
    case interests
    case intents
    case networkingGoals
    case networkingOfferings
    case availability
    case eventPresence
    var title: String {
        switch self {
        case .profession: return "Profession"
        case .bio: return "Biography"
        case .interests: return "Interests"
        case .intents: return "Networking intents"
        case .networkingGoals: return "Networking goals"
        case .networkingOfferings: return "Networking offerings"
        case .availability: return "Availability"
        case .eventPresence: return "Event participation"
        }
    }
}

nonisolated struct ProfileSharingPolicy: Equatable, Sendable {
    var hiddenFields: Set<ProfileSharingField> = []

    func applying(to profile: UserProfile) -> UserProfile {
        var copy = profile
        if hiddenFields.contains(.profession) { copy.profession = "" }
        if hiddenFields.contains(.bio) { copy.bio = "" }
        if hiddenFields.contains(.interests) { copy.interests = [] }
        if hiddenFields.contains(.intents) { copy.intents = [] }
        if hiddenFields.contains(.networkingGoals) { copy.networkingGoals = [] }
        if hiddenFields.contains(.networkingOfferings) { copy.networkingOfferings = [] }
        if hiddenFields.contains(.availability) { copy.availability = nil }
        if hiddenFields.contains(.eventPresence) { copy.eventPresence = nil }
        return copy
    }
}
