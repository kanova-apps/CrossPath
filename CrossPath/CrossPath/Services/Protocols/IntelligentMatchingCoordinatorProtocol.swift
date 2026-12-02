//
//  IntelligentMatchingCoordinatorProtocol.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import Foundation

@MainActor
protocol IntelligentMatchingCoordinatorProtocol: AnyObject {

    var isMatching: Bool { get }

    func match(
        currentUser: UserProfile,
        nearbyUsers: [UserProfile],
        completion: @escaping @MainActor (
            [IntelligentMatchResult]
        ) -> Void
    )

    func cancel()

    func invalidate(profileID: UUID)

    func retainProfiles(_ profileIDs: Set<UUID>)

    func clear()

    func releaseResources()
}
