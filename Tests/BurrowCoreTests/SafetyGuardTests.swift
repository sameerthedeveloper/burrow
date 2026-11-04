import XCTest

@testable import BurrowCore

final class SafetyGuardTests: XCTestCase {
    let home = NSHomeDirectory()
    var guardrail: SafetyGuard { SafetyGuard(home: home) }

    func item(_ path: String, _ category: BurrowCore.Category = .appCaches) -> CleanItem {
        CleanItem(
            path: path, name: "x", category: category, risk: .safe, bytes: 1,
            lastTouched: Date(), reason: "", disposable: true)
    }

    func testAllowsCacheFolder() {
        XCTAssertNoThrow(try guardrail.validate(item(home + "/Library/Caches/com.example.app")))
    }

    func testRejectsDocumentsAndKeychains() {
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Documents/thesis")))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Library/Keychains/login.keychain-db")))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Library/Application Support/AddressBook/x")))
    }

    func testRejectsRootsAndTraversal() {
        XCTAssertThrowsError(try guardrail.validate(item(home)))
        XCTAssertThrowsError(try guardrail.validate(item("/System/Library/Caches/x")))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Library/Caches/../../Documents/x")))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Library/Caches")))
    }

    func testProjectsOnlyAcceptKnownArtifacts() {
        XCTAssertNoThrow(try guardrail.validate(item(home + "/Developer/app/node_modules", .projects)))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Developer/app/src", .projects)))
        XCTAssertThrowsError(try guardrail.validate(item(home + "/Library/Foo/node_modules", .projects)))
    }

    func testBundleIDHeuristic() {
        XCTAssertTrue(Scanner.looksLikeBundleID("com.acme.tool"))
        XCTAssertFalse(Scanner.looksLikeBundleID("Slack"))
        XCTAssertFalse(Scanner.looksLikeBundleID("Google.Chrome.Thing"))
    }

    func testInstalledMatchingCoversHelpers() {
        let installed: Set<String> = ["com.acme.tool"]
        XCTAssertTrue(Scanner.isInstalled("com.acme.tool.helper", in: installed))
        XCTAssertFalse(Scanner.isInstalled("com.other.thing", in: installed))
    }
}
