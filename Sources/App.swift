import AppKit
import SwiftUI

#if !HIVE_TEST
@main @MainActor final class HiveApp: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let model = HiveModel()
    private let popover = NSPopover()
    private var overlay: HiveOverlay?
    private var item: NSStatusItem!
    private var timer: Timer?

    static func main() {
        let app = NSApplication.shared
        let delegate = HiveApp()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installEditingShortcuts()
        item = NSStatusBar.system.statusItem(withLength: StatusIcon.size.width + 4)
        if let button = item.button {
            model.statusIcon.apply(to: button)
            model.statusChanged = { [weak button] icon in
                if let button { icon.apply(to: button) }
            }
            button.target = self
            button.action = #selector(toggle)
        }
        popover.contentViewController = NSHostingController(rootView: HivePanel(model: model))
        popover.contentSize = HivePanel.size
        popover.delegate = self
        popover.behavior = .transient
        model.close = { [weak self] in self?.dismiss() }
        model.reopen = { [weak self] in self?.present() }
        model.expand = { [weak self] in self?.expand() }
        model.refresh()
        scheduleRefresh()
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.present() }
        }
    }

    // Accessory apps have no storyboard Edit menu to route these shortcuts
    // through the responder chain of the search field.
    private func installEditingShortcuts() {
        let main = NSMenu()
        main.addItem(withTitle: "蜂窝提醒", action: nil, keyEquivalent: "").submenu = NSMenu(title: "蜂窝提醒")
        let edit = NSMenu(title: "编辑")
        edit.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(withTitle: "编辑", action: nil, keyEquivalent: "").submenu = edit
        NSApp.mainMenu = main
    }

    @objc private func toggle() {
        if popover.isShown || overlay != nil { dismiss() } else { present() }
    }

    private func present() {
        guard let button = item.button, !popover.isShown, overlay == nil else { return }
        NSApp.activate(ignoringOtherApps: true)
        model.show()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        if !popover.isShown { hidePanel(); return }
        // With no text field the popover may stay visible but lose keyboard
        // focus when the full-screen panel gives up its key window.
        popover.contentViewController?.view.window?.makeKey()
        scheduleRefresh()
    }

    private func scheduleRefresh() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: model.refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.model.refresh() }
        }
        timer?.tolerance = model.refreshInterval * 0.08
    }

    private func expand() {
        guard overlay == nil, popover.isShown,
              let window = popover.contentViewController?.view.window,
              let screen = window.screen else { return }
        let origin = CGPoint(x: window.frame.midX - screen.frame.minX, y: screen.frame.maxY - window.frame.midY)
        let panel = HiveOverlay(model: model, screen: screen, origin: origin) { [weak self] in
            self?.finishOverlay(returnToPanel: true)
        }
        overlay = panel
        popover.animates = false
        popover.close()
        popover.animates = true
        panel.reveal()
    }

    private func dismiss() {
        if overlay != nil { finishOverlay(returnToPanel: false) }
        else { popover.performClose(nil) }
    }

    private func finishOverlay(returnToPanel: Bool) {
        guard let panel = overlay else { return }
        overlay = nil
        panel.orderOut(nil)
        if returnToPanel && NSApp.isActive { present() } else { hidePanel() }
    }

    func applicationDidResignActive(_ notification: Notification) {
        finishOverlay(returnToPanel: false)
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if let panel = overlay, panel.frame != panel.screen?.frame {
            finishOverlay(returnToPanel: false)
        }
    }

    func popoverDidClose(_ notification: Notification) {
        guard overlay == nil, !popover.isShown else { return }
        hidePanel()
    }

    private func hidePanel() {
        model.hide()
        scheduleRefresh()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        present()
        return true
    }
}
#endif
