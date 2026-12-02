//
//  SemanticEmbeddingCacheTests.swift
//  CrossPath
//
//  Created by Obyadur Rahman - EXT on 2026-12-01.
//

import XCTest
@testable import CrossPath

final class SemanticEmbeddingCacheTests: XCTestCase {

    // MARK: - Helpers

    private func key(
        _ text: String,
        modelType: EmbeddingModelType = .sentence,
        language: String = "en"
    ) -> EmbeddingCacheKey {

        EmbeddingCacheKey(
            text: text,
            modelType: modelType,
            language: language
        )
    }

    // MARK: - Cache Hits

    func testVectorIsCached() {

        var cache = SemanticEmbeddingCache()

        var loadCount = 0

        let first = cache.vector(
            for: key("swift")
        ) {

            loadCount += 1

            return [1, 2, 3]
        }

        let second = cache.vector(
            for: key("swift")
        ) {

            loadCount += 1

            return [4, 5, 6]
        }

        XCTAssertEqual(first, [1, 2, 3])

        XCTAssertEqual(second, first)

        XCTAssertEqual(loadCount, 1)

        XCTAssertEqual(cache.count, 1)
    }

    func testDifferentTextUsesDifferentEntries() {

        var cache = SemanticEmbeddingCache()

        _ = cache.vector(for: key("swift")) {

            [1, 2]
        }

        _ = cache.vector(for: key("python")) {

            [3, 4]
        }

        XCTAssertEqual(cache.count, 2)
    }

    // MARK: - Model Isolation

    func testEmbeddingModelsAreSeparated() {

        var cache = SemanticEmbeddingCache()

        let sentence = cache.vector(
            for: key(
                "swift",
                modelType: .sentence
            )
        ) {

            [1, 2]
        }

        let word = cache.vector(
            for: key(
                "swift",
                modelType: .word
            )
        ) {

            [3, 4]
        }

        XCTAssertNotEqual(sentence, word)

        XCTAssertEqual(cache.count, 2)
    }

    func testLanguagesAreSeparated() {

        var cache = SemanticEmbeddingCache()

        _ = cache.vector(
            for: key("chat", language: "en")
        ) {

            [1, 2]
        }

        _ = cache.vector(
            for: key("chat", language: "fr")
        ) {

            [3, 4]
        }

        XCTAssertEqual(cache.count, 2)
    }

    // MARK: - Unavailable Embeddings

    func testUnavailableEmbeddingIsCached() {

        var cache = SemanticEmbeddingCache()

        var loadCount = 0

        let first = cache.vector(
            for: key("unknown")
        ) {

            loadCount += 1

            return nil
        }

        let second = cache.vector(
            for: key("unknown")
        ) {

            loadCount += 1

            return [1, 2]
        }

        XCTAssertNil(first)

        XCTAssertNil(second)

        XCTAssertEqual(loadCount, 1)

        XCTAssertEqual(cache.count, 1)
    }

    // MARK: - Capacity

    func testMaximumCapacity() {

        var cache = SemanticEmbeddingCache(
            capacity: 3
        )

        for index in 0..<10 {

            _ = cache.vector(
                for: key("text-\(index)")
            ) {

                [Double(index)]
            }
        }

        XCTAssertEqual(cache.count, 3)

        XCTAssertEqual(
            cache.statistics.evictions,
            7
        )
    }

    func testInvalidCapacityUsesMinimumCapacity() {

        var cache = SemanticEmbeddingCache(
            capacity: 0
        )

        _ = cache.vector(for: key("first")) {

            [1]
        }

        _ = cache.vector(for: key("second")) {

            [2]
        }

        XCTAssertEqual(cache.count, 1)
    }

    // MARK: - LRU Eviction

    func testLeastRecentlyUsedEntryIsEvicted() {

        var cache = SemanticEmbeddingCache(
            capacity: 2
        )

        _ = cache.vector(for: key("first")) {

            [1]
        }

        _ = cache.vector(for: key("second")) {

            [2]
        }

        // Refresh first entry.

        _ = cache.vector(for: key("first")) {

            XCTFail("Expected cache hit")

            return nil
        }

        // Second entry should be evicted.

        _ = cache.vector(for: key("third")) {

            [3]
        }

        let first = cache.vector(
            for: key("first")
        ) {

            XCTFail("First entry should remain cached")

            return nil
        }

        XCTAssertEqual(first, [1])

        var wasReloaded = false

        _ = cache.vector(for: key("second")) {

            wasReloaded = true

            return [2]
        }

        XCTAssertTrue(wasReloaded)
    }

    // MARK: - Statistics

    func testCacheStatistics() {

        var cache = SemanticEmbeddingCache()

        _ = cache.vector(for: key("swift")) {

            [1]
        }

        _ = cache.vector(for: key("swift")) {

            [1]
        }

        _ = cache.vector(for: key("swift")) {

            [1]
        }

        let statistics = cache.statistics

        XCTAssertEqual(statistics.hits, 2)

        XCTAssertEqual(statistics.misses, 1)

        XCTAssertEqual(statistics.totalRequests, 3)

        XCTAssertEqual(statistics.entryCount, 1)

        XCTAssertEqual(
            statistics.hitRate,
            2.0 / 3.0,
            accuracy: 0.000001
        )
    }

    func testEmptyCacheStatistics() {

        let cache = SemanticEmbeddingCache()

        XCTAssertEqual(cache.statistics.hits, 0)

        XCTAssertEqual(cache.statistics.misses, 0)

        XCTAssertEqual(cache.statistics.hitRate, 0)

        XCTAssertEqual(cache.count, 0)
    }

    // MARK: - Clear

    func testClearCache() {

        var cache = SemanticEmbeddingCache()

        _ = cache.vector(for: key("swift")) {

            [1, 2]
        }

        cache.clear()

        XCTAssertEqual(cache.count, 0)

        XCTAssertEqual(cache.statistics.hits, 0)

        XCTAssertEqual(cache.statistics.misses, 0)

        XCTAssertEqual(cache.statistics.evictions, 0)
    }

    func testVectorIsReloadedAfterClear() {

        var cache = SemanticEmbeddingCache()

        var loadCount = 0

        _ = cache.vector(for: key("swift")) {

            loadCount += 1

            return [1]
        }

        cache.clear()

        _ = cache.vector(for: key("swift")) {

            loadCount += 1

            return [1]
        }

        XCTAssertEqual(loadCount, 2)
    }
}
