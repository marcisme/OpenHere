import XCTest

final class AccessibilityPermissionTests: XCTestCase {

    private func version(_ major: Int, _ minor: Int) -> OperatingSystemVersion {
        return OperatingSystemVersion(majorVersion: major, minorVersion: minor, patchVersion: 0)
    }

    func testSettingsPaneNameMatchesTheMacOSVersion() {
        let expected = [
            (version(12, 0), "Accessibility"),
            (version(26, 6), "Accessibility"),
            (version(27, 0), "Device Control and Data Access"),
            (version(27, 2), "Device Control and Data Access"),
            (version(27, 3), "System & App Protection Override"),
            (version(28, 0), "System & App Protection Override")
        ]
        for (version, name) in expected {
            XCTAssertEqual(AccessibilityPermission.settingsPaneName(for: version), name)
        }
    }

    func testInstructionsNameThePaneAndTheBrowser() {
        let new = AccessibilityPermission.instructions(browserName: "Safari", version: version(27, 3))
        XCTAssertTrue(new.contains("System & App Protection Override"))
        XCTAssertTrue(new.contains("select Safari and set it to Always"))

        let old = AccessibilityPermission.instructions(browserName: "Safari", version: version(26, 6))
        XCTAssertTrue(old.contains("› Accessibility,"))
        XCTAssertFalse(old.contains("Always"))
    }

}
