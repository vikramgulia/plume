import XCTest
@testable import Plume

final class IssueReporterTests: XCTestCase {
    func testPayloadHasRequiredFieldsAndOmitsEmptyContact() {
        let body = IssueReporter.payload(IssueReport(note: "hi", contact: "  ", log: "x"))
        XCTAssertEqual(body["app"], "plume")
        XCTAssertEqual(body["appKey"], "plume-public-v1")
        XCTAssertEqual(body["platform"], "macos")
        XCTAssertNil(body["contact"])
    }

    func testContactIncludedWhenGiven() {
        let body = IssueReporter.payload(IssueReport(note: "", contact: " a@b.co ", log: "x"))
        XCTAssertEqual(body["contact"], "a@b.co")
    }

    func testEmailValidation() {
        XCTAssertTrue(IssueReporter.isValidEmail(""))
        XCTAssertTrue(IssueReporter.isValidEmail("a@b.co"))
        XCTAssertFalse(IssueReporter.isValidEmail("nope"))
    }

    func testNoteIsCapped() {
        let body = IssueReporter.payload(IssueReport(note: String(repeating: "a", count: 5000), contact: "", log: ""))
        XCTAssertEqual(body["note"]?.count, 4000)
    }
}
