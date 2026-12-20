// Temporary test target in the fork runner only. No changes to application sources.
#if os(macOS)
import AppKit
import SwiftUI
import XCTest
import GiroCrabCore
@testable import GiroCrabUI

@MainActor
final class Sidebar3546Capture: XCTestCase {
    private func table(in view: NSView) -> NSTableView? {
        if let list = view as? NSTableView { return list }
        for subview in view.subviews {
            if let list = table(in: subview) { return list }
        }
        return nil
    }

    private func capture(_ view: NSView, rect: NSRect, to url: URL) throws {
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        guard rect.width > 100, rect.height > 100,
              let rep = view.bitmapImageRepForCachingDisplay(in: rect) else { return }
        view.cacheDisplay(in: rect, to: rep)
        let png = try XCTUnwrap(rep.representation(using: .png, properties: [:]))
        try png.write(to: url)
        print("Captured \(url.lastPathComponent), \(rep.pixelsWide)x\(rep.pixelsHigh), \(png.count) bytes")
    }

    private func show(_ model: AppModel, as name: String, dark: Bool = false,
                      size: AppTextSize = .standard, width: CGFloat = 296) async throws {
        let prefix = try XCTUnwrap(ProcessInfo.processInfo.environment["PROOF_PREFIX"])
        let window = NSWindow(contentRect: NSRect(x: 12, y: 25, width: width, height: 640),
                              styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.backgroundColor = dark ? .black : .white
        let host = NSHostingView(rootView: SidebarView()
            .environment(model)
            .listSettingsEnvironment()
            .appTextSize(size)
            .environment(\.surfaceStyle, .tinted)
            .environment(\.colorScheme, dark ? .dark : .light)
            .defaultAppStorage(AppDefaults.store)
            .frame(width: width, height: 640))
        window.contentView = host
        defer { window.orderOut(nil); window.contentView = nil }
        window.makeKeyAndOrderFront(nil)
        try await Task.sleep(for: .milliseconds(750))
        if let list = table(in: host) {
            window.makeFirstResponder(list)
            try await Task.sleep(for: .milliseconds(250))
            print("Table rows \(list.numberOfRows), selected row \(list.selectedRow)")
            try capture(list, rect: list.visibleRect,
                        to: URL(fileURLWithPath: prefix + "-" + name + "-table.png"))
        }
        try capture(host, rect: host.bounds, to: URL(fileURLWithPath: prefix + "-" + name + ".png"))
    }

    func testDemoSidebar() async throws {
        _ = NSApplication.shared
        AppDefaults.store.set(SidebarDensity.compact.rawValue, forKey: SidebarDensity.defaultsKey)
        let model = AppModel(options: LaunchOptions(arguments: ["--demo-seed"], environment: [:]))
        XCTAssertTrue(model.isDemo)
        model.accountView = .byGroup
        let first = try XCTUnwrap(model.allAccounts.first { $0.name.contains("Girokonto") })
        model.sidebarSelection = .allAccounts
        try await show(model, as: "standard")
        model.sidebarSelection = .account(first.id)
        try await show(model, as: "auswahl")
        try await show(model, as: "dunkel", dark: true)
        try await show(model, as: "gross", size: .larger, width: 385)
        try await show(model, as: "schmal", width: 240)
        // The extra boundary cases change demo counts only, never layout or app code.
        for value: UInt32 in [100, 1_000] {
            var groups = model.groups
            var tree = model.userGroups
            for i in groups.indices {
                for j in groups[i].accounts.indices where groups[i].accounts[j].id == first.id {
                    groups[i].accounts[j].newCount = value
                }
            }
            for i in tree.indices {
                for j in tree[i].accounts.indices where tree[i].accounts[j].id == first.id {
                    tree[i].accounts[j].newCount = value
                }
            }
            model.groups = groups
            model.userGroups = tree
            model.rebuildAccountIndex()
            try await show(model, as: "demo-\(value)")
        }
    }
}
#endif
