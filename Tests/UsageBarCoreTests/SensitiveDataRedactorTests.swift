import XCTest
@testable import UsageBarCore

/// Risk covered: a wrong redaction pattern leaks credentials into the log.
final class SensitiveDataRedactorTests: XCTestCase {

    // MARK: - redactText

    func testRedactTextSessionKeyPattern() {
        let text = "sessionKey=abcdefghij1234567890abcdef and more"
        let redacted = SensitiveDataRedactor.redactText(text)
        XCTAssertTrue(redacted.contains("sessionKey=***REDACTED***"))
        XCTAssertFalse(redacted.contains("abcdefghij1234567890abcdef"))
    }

    func testRedactTextOrganizationIdPattern() {
        let text = "org id: 12345678-1234-1234-1234-123456789012 done"
        let redacted = SensitiveDataRedactor.redactText(text)
        XCTAssertTrue(redacted.contains("********-****-****-****-************"))
        XCTAssertFalse(redacted.contains("12345678-1234-1234-1234-123456789012"))
    }

    func testRedactTextCookiePattern() {
        let text = "Cookie: sessionKey=abcdefghij1234567890abcdef"
        let redacted = SensitiveDataRedactor.redactText(text)
        XCTAssertEqual(redacted, "Cookie: sessionKey=***REDACTED***")
    }

    func testRedactTextLeavesUnrelatedContentUnchanged() {
        let text = "no sensitive data here, just a normal log line"
        XCTAssertEqual(SensitiveDataRedactor.redactText(text), text)
    }
}
