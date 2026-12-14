import XCTest
@testable import Plume

final class DiagRedactorTests: XCTestCase {
    func testPathsAreRemoved() {
        let out = DiagRedactor.redact("failed: /Users/vikram/Library/Application Support/Plume/x.m4a not found")
        XCTAssertFalse(out.contains("vikram"))
        XCTAssertTrue(out.contains("<path>"))
    }

    func testEmailAndQuotedNamesAreRemoved() {
        let out = DiagRedactor.redact("matched 'Jane Doe' contact jane@example.com")
        XCTAssertFalse(out.contains("Jane"))
        XCTAssertFalse(out.contains("example.com"))
    }

    func testFileNamesAreRemoved() {
        let out = DiagRedactor.redact("start output=Recording Board Review.m4a")
        XCTAssertFalse(out.contains("Board"))
    }

    func testPlainTechnicalLinesAreUnchanged() {
        let line = "MIC buffer #100 rate=48000.0 frames=4800"
        XCTAssertEqual(DiagRedactor.redact(line), line)
    }

    func testSanitizeLogDropsUnknownTagsAndOldNames() {
        let log = """
        2026-12-14T17:34:41Z MIC input device: Vikram's AirPods bluetooth=true builtIn=false
        2026-12-14T17:34:42Z NOTE something odd
        2026-12-14T17:54:50Z SPEAKER matched 'Surabhi' score=0.8
        2026-12-14T17:54:51Z WRITER start format=m4a output=Recording 2026-12-14 10.34.41.m4a
        2026-12-14T17:54:52Z SCK buffer #100 rate=48000.0 ch=2 frames=960
        """
        let out = DiagRedactor.sanitizeLog(log, maxLines: 100)
        XCTAssertFalse(out.contains("Surabhi"))
        XCTAssertFalse(out.contains("NOTE"))
        XCTAssertFalse(out.contains(".m4a"))
        XCTAssertTrue(out.contains("SCK buffer #100"))
    }

    func testSanitizeLogKeepsOnlyNewestLines() {
        let log = (1...10).map { "2026-12-14T17:00:0\($0 % 10)Z REC line \($0)" }.joined(separator: "\n")
        let out = DiagRedactor.sanitizeLog(log, maxLines: 3)
        XCTAssertEqual(out.split(separator: "\n").count, 3)
        XCTAssertTrue(out.contains("line 10"))
    }
}
