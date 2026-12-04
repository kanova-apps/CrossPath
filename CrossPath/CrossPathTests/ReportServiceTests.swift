import XCTest
@testable import CrossPath

final class ReportServiceTests: XCTestCase {
    @MainActor func testDraftAndURL() throws {
        let id = UUID()
        let draft = ReportService.draft(profileID: id, reason: .harassment, details: "A & B + C? # café")
        XCTAssertTrue(draft.contains(id.uuidString))
        let url = try XCTUnwrap(ReportService.mailURL(body: draft))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, AppConfiguration.supportEmail)
        XCTAssertEqual(components.queryItems?.first(where: { $0.name == "body" })?.value, draft)
    }
    @MainActor func testReportReference() {
        let reference = UUID()
        let draft = ReportService.draft(profileID: UUID(), reason: .other, details: "Example", reportID: reference)
        XCTAssertTrue(draft.contains("Report ID: " + reference.uuidString))
    }
    @MainActor func testDetailsLimit() {
        let draft = ReportService.draft(profileID: UUID(), reason: .other, details: String(repeating: "x", count: 501))
        XCTAssertTrue(draft.hasSuffix(String(repeating: "x", count: 500)))
        XCTAssertFalse(draft.hasSuffix(String(repeating: "x", count: 501)))
    }
}
