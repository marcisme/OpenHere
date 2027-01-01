//
//  AccessibilityPermission.swift
//  OpenHere
//

import Foundation
@preconcurrency import ApplicationServices

enum AccessibilityPermission {

    // Never prompts: OpenHere shows its own banner while it waits for the permission.
    static func isGranted(forBrowser bundleIdentifier: String) -> Bool {
        guard AXIsProcessTrusted() else { return false }
        guard #available(macOS 27.3, *) else { return true }
        // Since macOS 27.3 access can be limited to single apps, and AXIsProcessTrusted() is true if any app is allowed.
        let options = [kAXTrustedCheckOptionTargetBundleIdentifier as String: bundleIdentifier]
        return AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    static func settingsPaneName(for version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
        switch (version.majorVersion, version.minorVersion) {
        case (27, 3...), (28..., _):
            return "System & App Protection Override"
        case (27, _):
            return "Device Control and Data Access"
        default:
            return "Accessibility"
        }
    }

    static func instructions(browserName: String, version: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
        let pane = settingsPaneName(for: version)
        let intro = "OpenHere needs permission to find \(browserName) windows in the current Space. In System Settings › Privacy & Security › \(pane), "
        if pane == "System & App Protection Override" {
            return intro + "click +, choose OpenHere, select \(browserName) and set it to Always."
        }
        return intro + "turn on OpenHere. If it is not in the list, click + and add it from Applications."
    }

}
