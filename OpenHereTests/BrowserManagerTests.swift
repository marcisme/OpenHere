import XCTest

final class FakeBrowser: NSObject, Browser {
    private(set) var opened: [(url: String, target: BrowserTarget)] = []

    func openURL(_ url: String, in browserTarget: BrowserTarget) {
        opened.append((url, browserTarget))
    }

    func openURL(_ url: String, in browserTarget: BrowserTarget, andActivate activate: Bool) {
        opened.append((url, browserTarget))
    }
}

// Keeps settings in memory, so tests leave no files behind and can't affect each other.
final class InMemoryDefaults: UserDefaults {
    private var values: [String: Any] = [:]

    override func object(forKey defaultName: String) -> Any? { values[defaultName] }
    override func value(forKey key: String) -> Any? { values[key] }
    override func string(forKey defaultName: String) -> String? { values[defaultName] as? String }
    override func double(forKey defaultName: String) -> Double { values[defaultName] as? Double ?? 0 }
    override func set(_ value: Any?, forKey defaultName: String) { values[defaultName] = value }
    override func synchronize() -> Bool { true }
}

final class BrowserManagerTests: XCTestCase {

    private let safari = "com.apple.Safari"
    private let preview = "com.apple.SafariTechnologyPreview"
    private let chrome = "com.google.Chrome"
    private let defaults = InMemoryDefaults()

    private func makeManager(installed: Set<String>, browsers: [String: Browser]? = nil, granted: Set<String> = []) -> BrowserManager {
        let anyApp = Bundle(for: FakeBrowser.self).bundleURL
        return BrowserManager(defaults: defaults,
                              supportedBrowsers: browsers ?? BrowserManager.defaultBrowsers,
                              applicationURL: { installed.contains($0) ? anyApp : nil },
                              isPermissionGranted: { granted.contains($0) })
    }

    func testSavesTheBrowserShownAtTheSelectedIndex() {
        // Dictionary order changes, so repeat this to hit every order.
        for _ in 0..<50 {
            let manager = makeManager(installed: [safari, chrome])
            XCTAssertEqual(manager.browserDescriptions.count, 2)
            for (index, browser) in manager.browserDescriptions.enumerated() {
                manager.setTargetBrowser(index: index)
                XCTAssertEqual(defaults.targetBrowserBundleIdentifier, browser.bundleIdentifier)
            }
        }
    }

    func testIgnoresAnInvalidIndex() {
        let manager = makeManager(installed: [safari])
        manager.setTargetBrowser(index: -1)
        manager.setTargetBrowser(index: 1)
        XCTAssertNil(defaults.targetBrowserBundleIdentifier)
    }

    func testKeepsTheSavedBrowserIfItIsInstalled() {
        defaults.targetBrowserBundleIdentifier = chrome
        XCTAssertEqual(makeManager(installed: [safari, chrome]).targetBrowserBundleIdentifier, chrome)
    }

    func testFallsBackToSafariIfTheSavedBrowserIsNotInstalled() {
        defaults.targetBrowserBundleIdentifier = preview
        XCTAssertEqual(makeManager(installed: [safari, chrome]).targetBrowserBundleIdentifier, safari)
    }

    func testFallsBackToSafariIfNoBrowserIsSaved() {
        XCTAssertEqual(makeManager(installed: [safari, chrome]).targetBrowserBundleIdentifier, safari)
    }

    func testFallsBackToAnotherInstalledBrowserWithoutSafari() {
        XCTAssertEqual(makeManager(installed: [chrome]).targetBrowserBundleIdentifier, chrome)
    }

    func testOpensTheLinkIfNoBrowserIsSavedAndNoneIsRunning() {
        let identifier = "test.openhere.not-running"
        let browser = FakeBrowser()
        makeManager(installed: [identifier], browsers: [identifier: browser]).openURL(url: "https://example.com/a?b=c")
        XCTAssertEqual(browser.opened.map(\.url), ["https://example.com/a?b=c"])
        XCTAssertEqual(browser.opened.map(\.target), [.default])
    }

    func testPermissionIsCheckedForTheSelectedBrowser() {
        defaults.targetBrowserBundleIdentifier = safari
        let manager = makeManager(installed: [safari, chrome], granted: [safari])
        XCTAssertTrue(manager.isAccessibilityEnabledForTargetBrowser)
        for (index, browser) in manager.browserDescriptions.enumerated() {
            XCTAssertEqual(manager.isAccessibilityEnabled(forBrowserAt: index), browser.bundleIdentifier == safari)
        }
    }

}
