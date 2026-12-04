import Foundation
import XCTest
@testable import CrossPath

final class MatchCacheServiceTests: XCTestCase {
    @MainActor
    func testRepeatedResult() throws {
        let cache = MatchCacheService()
        let a = UserProfile(interests: ["Swift"], intents: [])
        let b = UserProfile(interests: ["Swift"], intents: [])
        let first = cache.match(currentUser: a, nearbyUser: b)
        XCTAssertEqual(cache.match(currentUser: a, nearbyUser: b), first)
        XCTAssertEqual(cache.count, 1)
    }

    @MainActor
    func testRemoteChange() throws {
        let cache = MatchCacheService()
        let a = UserProfile(interests: ["Swift"], intents: [])
        var b = UserProfile(interests: ["Swift"], intents: [])
        let first = cache.match(currentUser: a, nearbyUser: b)
        b.interests = ["Painting"]
        XCTAssertNotEqual(cache.match(currentUser: a, nearbyUser: b).score, first.score)
        XCTAssertEqual(cache.count, 1)
    }

    @MainActor
    func testLocalChange() throws {
        let cache = MatchCacheService()
        let a = UserProfile(interests: ["Swift"], intents: [])
        let b = UserProfile(interests: ["Swift"], intents: [])
        _ = cache.match(currentUser: a, nearbyUser: b)
        _ = cache.match(currentUser: a, nearbyUser: UserProfile())
        var changed = a
        changed.interests = []
        XCTAssertEqual(cache.match(currentUser: changed, nearbyUser: b).score, 0)
        XCTAssertEqual(cache.count, 1)
    }

    @MainActor
    func testRetention() throws {
        let cache = MatchCacheService()
        let a = UserProfile(interests: ["Swift"], intents: [])
        let b = UserProfile(interests: ["Swift"], intents: [])
        _ = cache.match(currentUser: a, nearbyUser: b)
        _ = cache.match(currentUser: a, nearbyUser: UserProfile())
        cache.retainProfiles([b.id])
        XCTAssertEqual(cache.count, 1)
        cache.invalidate(profileID: b.id)
        XCTAssertEqual(cache.count, 0)
    }

    @MainActor
    func testClear() throws {
        let cache = MatchCacheService()
        let a = UserProfile(interests: ["Swift"], intents: [])
        let b = UserProfile(interests: ["Swift"], intents: [])
        _ = cache.match(currentUser: a, nearbyUser: b)
        cache.clear()
        XCTAssertEqual(cache.count, 0)
    }

}
