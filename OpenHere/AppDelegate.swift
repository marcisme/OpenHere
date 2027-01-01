//
//  AppDelegate.swift
//  OpenHere
//
//  Created by Marc Schwieterman on 7/30/16.
//  Copyright © 2016 Marc Schwieterman. All rights reserved.
//

import Cocoa

@main
@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {

    @IBOutlet weak var window: NSWindow!
    @IBOutlet weak var browserPopUpButton: NSPopUpButton!
    @IBOutlet weak var setDefaultBrowserButton: NSButton!

    private let defaults = UserDefaults.standard
    private let browserManager = BrowserManager()

    private var isOpeningURL = false

    func applicationWillFinishLaunching(_ notification: Notification) {
        defaults.registerDefaultVales()
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURLEvent(event:withReplyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isOpeningURL else { return }
        browserManager.browserDescriptions.forEach { browser in
            add(browser: browser, toPopUpButton: browserPopUpButton)
        }
        updateAccessibilityBanner()
        // Keep checking: the permission can be granted or expire while the window is open, and it depends on the browser.
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateAccessibilityBanner() }
        }
    }

    private var accessibilityBanner: AccessibilityBanner?
    private var replacedTopConstraints: [NSLayoutConstraint] = []

    private func updateAccessibilityBanner() {
        let isGranted = browserManager.isAccessibilityEnabled(forBrowserAt: browserPopUpButton.indexOfSelectedItem)
        let browserName = (browserPopUpButton.titleOfSelectedItem ?? "your browser").replacingOccurrences(of: ".app", with: "")
        if let banner = accessibilityBanner {
            guard !banner.isGranted else { return }
            isGranted ? accessibilityGranted() : banner.showInstructions(browserName: browserName)
        } else if !isGranted {
            showAccessibilityBanner(browserName: browserName)
        }
    }

    // shows a banner above the controls until OpenHere may access the selected browser
    private func showAccessibilityBanner(browserName: String) {
        let contentView = window.contentView!
        let banner = AccessibilityBanner(browserName: browserName, target: self, action: #selector(openAccessibilitySettings))
        banner.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(banner)

        replacedTopConstraints = contentView.constraints.filter {
            $0.firstAttribute == .top && $0.secondItem === contentView && $0.secondAttribute == .top
        }
        NSLayoutConstraint.deactivate(replacedTopConstraints)
        NSLayoutConstraint.activate([
            banner.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 20),
            banner.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            banner.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20)
        ] + replacedTopConstraints.map {
            ($0.firstItem as! NSView).topAnchor.constraint(equalTo: banner.bottomAnchor, constant: 20)
        })
        accessibilityBanner = banner
        updateDefaultBrowserButton()
        fitWindowToContent()
        // macOS may not activate OpenHere, for example right after a link was opened. Show the banner anyway.
        window.orderFrontRegardless()
    }

    private func accessibilityGranted() {
        accessibilityBanner?.showGranted()
        fitWindowToContent()
        updateDefaultBrowserButton()
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self = self else { return }
            self.accessibilityBanner?.removeFromSuperview()
            self.accessibilityBanner = nil
            NSLayoutConstraint.activate(self.replacedTopConstraints)
            self.fitWindowToContent()
        }
    }

    private func updateDefaultBrowserButton() {
        let isWaiting = accessibilityBanner.map { !$0.isGranted } ?? false
        setDefaultBrowserButton.isEnabled = !isWaiting && !browserManager.isDefaultBrowser
    }

    private func fitWindowToContent() {
        let contentView = window.contentView!
        contentView.layoutSubtreeIfNeeded()
        let frame = window.frame
        let size = window.frameRect(forContentRect: NSRect(origin: .zero, size: NSSize(width: contentView.frame.width, height: contentView.fittingSize.height))).size
        // keep the top edge in place while the height changes
        window.setFrame(NSRect(x: frame.minX, y: frame.maxY - size.height, width: size.width, height: size.height), display: true, animate: window.isVisible)
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(AccessibilityPermission.settingsURL)
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        defer { isOpeningURL = false }
        guard !isOpeningURL else { return }
        if browserManager.isDefaultBrowser {
            setDefaultBrowserButton.isEnabled = false
        }
        window.makeKeyAndOrderFront(self)
    }

    private func add(browser: BrowserDescription, toPopUpButton: NSPopUpButton) {
        let image = browser.image
        let height = browserPopUpButton.fittingSize.height
        image.size = NSSize(width: height, height: height)

        browserPopUpButton.addItem(withTitle: browser.name)
        let item = browserPopUpButton.lastItem!
        item.image = image

        if browser.isTargetBrowser {
            browserPopUpButton.select(item)
        }
    }

    @IBAction func browserPopUpButtonChanged(button: NSPopUpButton) {
        setTargetBrowserToSelectedBrowser()
        updateAccessibilityBanner()
    }

    @IBAction func setDefaultBrowser(_ sender: NSButton) {
        setDefaultBrowserButton.isEnabled = false
        browserManager.setDefaultBrowser()
        setTargetBrowserToSelectedBrowser()
    }

    private func setTargetBrowserToSelectedBrowser() {
        browserManager.setTargetBrowser(index: browserPopUpButton.indexOfSelectedItem)
    }

    @objc private func handleGetURLEvent(event: NSAppleEventDescriptor, withReplyEvent replyEvent: NSAppleEventDescriptor) {
        isOpeningURL = true
        if let urlAsString = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue {
            open([urlAsString])
        }
    }

    // macOS also makes the default browser the default app for HTML files. Links don't end up here, see handleGetURLEvent.
    func application(_ application: NSApplication, open urls: [URL]) {
        isOpeningURL = true
        open(urls.map(\.absoluteString))
    }

    private func open(_ urls: [String]) {
        urls.forEach(browserManager.openURL(url:))
        guard browserManager.isAccessibilityEnabledForTargetBrowser else {
            // without Accessibility every link opens in a new window: stay open and show the banner
            isOpeningURL = false
            return
        }
        NSRunningApplication.current.terminate()
    }

}

final class AccessibilityBanner: NSBox {

    private let icon = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "Permission needed")
    private let message = NSTextField(wrappingLabelWithString: "")
    private let details = NSStackView()
    private(set) var isGranted = false

    init(browserName: String, target: AnyObject, action: Selector) {
        super.init(frame: .zero)
        boxType = .custom
        titlePosition = .noTitle
        borderWidth = 0
        cornerRadius = 10
        fillColor = NSColor.systemOrange.withAlphaComponent(0.15)

        icon.image = NSImage(systemSymbolName: "lock.shield.fill", accessibilityDescription: nil)
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 24, weight: .regular)
        icon.contentTintColor = .systemOrange

        titleLabel.font = .boldSystemFont(ofSize: NSFont.systemFontSize)

        let smallFont = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        showInstructions(browserName: browserName)
        message.font = smallFont
        message.textColor = .secondaryLabelColor
        message.preferredMaxLayoutWidth = 350

        let button = NSButton(title: "Open System Settings", target: target, action: action)
        button.keyEquivalent = "\r"
        let spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.startAnimation(nil)
        let waiting = NSTextField(labelWithString: "Waiting for permission…")
        waiting.font = smallFont
        waiting.textColor = .secondaryLabelColor

        let actions = NSStackView(views: [button, spinner, waiting])
        actions.spacing = 8
        details.setViews([message, actions], in: .leading)
        details.orientation = .vertical
        details.alignment = .leading
        details.spacing = 10

        let text = NSStackView(views: [titleLabel, details])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 4

        let row = NSStackView(views: [icon, text])
        row.alignment = .top
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView!.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView!.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: contentView!.bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: contentView!.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(lessThanOrEqualTo: contentView!.trailingAnchor, constant: -14)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showInstructions(browserName: String) {
        message.stringValue = AccessibilityPermission.instructions(browserName: browserName)
    }

    func showGranted() {
        isGranted = true
        icon.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)
        icon.contentTintColor = .systemGreen
        titleLabel.stringValue = "Permission is on"
        details.isHidden = true
        fillColor = NSColor.systemGreen.withAlphaComponent(0.15)
    }

}
