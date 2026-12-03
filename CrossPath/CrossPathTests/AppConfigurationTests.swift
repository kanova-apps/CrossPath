import XCTest
@testable import CrossPath

final class AppConfigurationTests: XCTestCase {
    func testPublishedURLs() {
        let base = "https://kanova-apps.github.io/"
        XCTAssertEqual(AppConfiguration.websiteURL.absoluteString, base)
        XCTAssertEqual(AppConfiguration.crossPathURL.absoluteString, base + "crosspath/")
        XCTAssertEqual(AppConfiguration.privacyPolicyURL.absoluteString, base + "crosspath/privacy/")
        XCTAssertEqual(AppConfiguration.termsOfUseURL.absoluteString, base + "crosspath/terms/")
        XCTAssertEqual(AppConfiguration.communityGuidelinesURL.absoluteString, base + "crosspath/community/")
        XCTAssertEqual(AppConfiguration.supportURL.absoluteString, base + "crosspath/support/")
    }
}
