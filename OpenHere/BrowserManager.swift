//
//  BrowserManager.swift
//  OpenHere
//
//  Created by Marc Schwieterman on 8/13/16.
//  Copyright © 2016 Marc Schwieterman. All rights reserved.
//

import Cocoa
@preconcurrency import ApplicationServices

struct BrowserDescription {
    let bundleIdentifier: String
    let name: String
    let image: NSImage
    let isTargetBrowser: Bool
}

class BrowserManager {

    private let defaults: UserDefaults
    private let supportedBrowsers: [String: Browser]
    private let applicationURL: (String) -> URL?
    private let isPermissionGranted: (String) -> Bool

    init(defaults: UserDefaults = .standard,
         supportedBrowsers: [String: Browser] = BrowserManager.defaultBrowsers,
         applicationURL: @escaping (String) -> URL? = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) },
         isPermissionGranted: @escaping (String) -> Bool = AccessibilityPermission.isGranted(forBrowser:)) {
        self.defaults = defaults
        self.supportedBrowsers = supportedBrowsers
        self.applicationURL = applicationURL
        self.isPermissionGranted = isPermissionGranted
    }

    lazy var browserDescriptions: [BrowserDescription] = {
        return self.supportedBrowsers.keys.compactMap { bundleIdentifier -> BrowserDescription? in
            guard let applicationURL = self.applicationURL(bundleIdentifier) else {
                return nil
            }
            let resourceValues = try! applicationURL.resourceValues(forKeys: [.effectiveIconKey, .nameKey])
            let name = resourceValues.name!
            let image = resourceValues.effectiveIcon as! NSImage
            return BrowserDescription(bundleIdentifier: bundleIdentifier, name: name, image: image, isTargetBrowser: self.isTargetBrowser(bundleIdentifier))
        }
    }()

    private func isTargetBrowser(_ bundleIdentifier: String) -> Bool {
        if isDefaultBrowser {
            return bundleIdentifier == targetBrowserBundleIdentifier
        } else {
            return bundleIdentifier == defaultBrowserBundleIdentifier
        }
    }

    var isDefaultBrowser: Bool {
        return defaultBrowserBundleIdentifier == Bundle.main.bundleIdentifier!
    }

    // The saved browser can be missing or uninstalled, for example if OpenHere was made the default browser in
    // System Settings. Fall back to an installed browser, so links don't get lost.
    var targetBrowserBundleIdentifier: String {
        if let saved = defaults.targetBrowserBundleIdentifier, supportedBrowsers[saved] != nil, applicationURL(saved) != nil {
            return saved
        }
        let installed = supportedBrowsers.keys.filter { applicationURL($0) != nil }.sorted()
        return installed.contains(BBI.safari) ? BBI.safari : installed.first ?? BBI.safari
    }

    func isAccessibilityEnabled(forBrowserAt index: Int) -> Bool {
        guard browserDescriptions.indices.contains(index) else { return isAccessibilityEnabledForTargetBrowser }
        return isPermissionGranted(browserDescriptions[index].bundleIdentifier)
    }

    var isAccessibilityEnabledForTargetBrowser: Bool {
        return isPermissionGranted(targetBrowserBundleIdentifier)
    }

    private struct BrowserBundleIdentifier {
        static let safari = "com.apple.Safari"
        static let safariTechnologyPreview = "com.apple.SafariTechnologyPreview"
        static let chrome = "com.google.Chrome"
    }

    private typealias BBI = BrowserBundleIdentifier

    static var defaultBrowsers: [String: Browser] { [
        BBI.safariTechnologyPreview: SafariTechnologyPreview(bundleIdentifier: BBI.safariTechnologyPreview),
        BBI.safari: Safari(bundleIdentifier: BBI.safari),
        BBI.chrome: Chrome(bundleIdentifier: BBI.chrome)
    ] }

    private lazy var defaultBrowserBundleIdentifier: String = {
        let url = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "http:")!)!
        let bundle = Bundle(url: url)!
        return bundle.bundleIdentifier!
    }()

    func setDefaultBrowser() {
        LSSetDefaultHandlerForURLScheme("http" as CFString, Bundle.main.bundleIdentifier! as CFString)
    }

    func setTargetBrowser(index: Int) {
        guard browserDescriptions.indices.contains(index) else { return }
        defaults.targetBrowserBundleIdentifier = browserDescriptions[index].bundleIdentifier
    }

    func openURL(url: String) {
        let target = targetBrowserBundleIdentifier
        let pid = NSRunningApplication.runningApplications(withBundleIdentifier: target).first?.processIdentifier
        let browser = supportedBrowsers[target]

        defer { defaults.timeOfLastActivation = Date() }

        let hasWindowInCurrentSpace = pid.map { AXUIElementCreateApplication($0).hasWindowInCurrentSpace }
        switch hasWindowInCurrentSpace {
        case true?:
            browser?.openURL(url, in: .newTab, andActivate: shouldActivate)
        case false?:
            browser?.openURL(url, in: .newWindow, andActivate: shouldActivate)
        default:
            browser?.openURL(url, in: .default)
        }
    }

    private var shouldActivate: Bool {
        let timeOfLastActivation = defaults.timeOfLastActivation
        let timeSinceLastActivation = abs(timeOfLastActivation?.timeIntervalSinceNow ?? 0)
        let activate = timeSinceLastActivation > defaults.activationDelayInterval
        return activate
    }

}
