import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    let store = MaskStore()
    private(set) var overlays: [UUID: OverlayWindow] = [:]
    private var controlWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var hotKeys: GlobalHotKeys?

    func applicationDidFinishLaunching(_ notification: Notification) {
        createMainMenu()
        createStatusItem()
        store.onChange = { [weak self] in self?.synchronizeWindows() }
        if store.masks.isEmpty { store.add() }
        synchronizeWindows()
        hotKeys = GlobalHotKeys { [weak self] action in
            guard let self else { return }
            switch action {
            case .visibility: self.store.toggleVisibility()
            case .lock: self.store.setAllLocked(!self.store.allLocked)
            case .newMask: self.store.add(); self.showControls()
            case .controls: self.showControls()
            }
        }
        if hotKeys?.register() != true {
            store.shortcutMessage = tr("일부 단축키를 등록하지 못했습니다. 메뉴 막대에서 조작하세요.", "Some shortcuts are in use. Use the menu bar instead.")
        }
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        showControls()
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.saveNow()
        hotKeys?.unregister()
        NotificationCenter.default.removeObserver(self)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showControls()
        return true
    }

    func synchronizeWindows() {
        let ids = Set(store.masks.map(\.id))
        for id in Array(overlays.keys) where !ids.contains(id) {
            overlays.removeValue(forKey: id)?.close()
        }
        for mask in store.masks {
            if overlays[mask.id] == nil {
                overlays[mask.id] = OverlayWindow(mask: mask, store: store) { [weak self] in self?.showControls() }
            }
            overlays[mask.id]?.apply(mask, selected: mask.id == store.selectedID, visible: store.isVisible)
        }
        statusItem?.button?.image = NSImage(systemSymbolName: store.isVisible && !store.masks.isEmpty
                                          ? "rectangle.inset.filled" : "rectangle.dashed",
                                          accessibilityDescription: tr("Veil 화면 가리개", "Veil Screen Masks"))
        statusItem?.button?.toolTip = "Veil · \(store.isVisible ? tr("가림창 \(store.masks.count)개 표시 중", "\(store.masks.count) masks visible") : tr("가림창 숨김 중", "Masks hidden"))"
    }

    @objc func showControls() {
        if controlWindow == nil {
            let content = ControlView(store: store) { [weak self] in
                guard let self else { return }
                self.store.setAllLocked(true)
                if !self.store.isVisible { self.store.toggleVisibility() }
                self.store.saveNow()
                self.controlWindow?.orderOut(nil)
            }
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 760),
                                  styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                                  backing: .buffered, defer: false)
            window.title = tr("Veil · 화면 가리개", "Veil · Screen Masks")
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.minSize = NSSize(width: 410, height: 620)
            window.maxSize = NSSize(width: 580, height: 1100)
            window.contentView = NSHostingView(rootView: content)
            window.backgroundColor = NSColor(srgbRed: 0.065, green: 0.078, blue: 0.09, alpha: 1)
            window.appearance = NSAppearance(named: .darkAqua)
            window.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications]
            window.delegate = self
            if let screen = NSScreen.main {
                let area = screen.visibleFrame
                let height = min(760, area.height - 24)
                window.setFrame(NSRect(x: area.maxX - 464, y: area.midY - height / 2, width: 440, height: height), display: false)
            } else { window.center() }
            controlWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        controlWindow?.makeKeyAndOrderFront(nil)
        controlWindow?.orderFrontRegardless()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func createStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuWillOpen(_ menu: NSMenu) {
        menu.removeAllItems()
        addItem(tr("Veil 설정 패널", "Veil Controls"), action: #selector(showControls), key: "p", to: menu)
        menu.addItem(.separator())
        addItem(tr("새 가림창", "New Mask"), action: #selector(newMask), key: "n", to: menu)
        addItem(store.isVisible ? tr("모두 숨기기", "Hide All") : tr("모두 표시", "Show All"), action: #selector(toggleVisibility), key: "h", to: menu)
        addItem(store.allLocked ? tr("모두 잠금 해제", "Unlock All") : tr("모두 잠금", "Lock All"), action: #selector(toggleLock), key: "l", to: menu)
        addItem(tr("모두 완전 가림", "Solid Cover All"), action: #selector(solidify), to: menu)
        menu.addItem(.separator())
        for mask in store.masks {
            let item = NSMenuItem(title: "\(mask.isLocked ? "🔒 " : "")\(mask.name) · \(mask.mode.title)",
                                  action: #selector(selectMask(_:)), keyEquivalent: "")
            item.representedObject = mask.id
            item.target = self
            menu.addItem(item)
        }
        if !store.masks.isEmpty { menu.addItem(.separator()) }
        let quit = NSMenuItem(title: tr("Veil 종료", "Quit Veil"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func addItem(_ title: String, action: Selector, key: String = "", to menu: NSMenu) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        if !key.isEmpty { item.keyEquivalentModifierMask = [.control, .option, .command] }
        menu.addItem(item)
    }

    private func createMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        let quit = NSMenuItem(title: tr("Veil 종료", "Quit Veil"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenu.addItem(quit)
        appItem.submenu = appMenu
        main.addItem(appItem)
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: tr("편집", "Edit"))
        for (title, selector, key) in [(tr("실행 취소", "Undo"), Selector(("undo:")), "z"),
                                      (tr("잘라내기", "Cut"), #selector(NSText.cut(_:)), "x"),
                                      (tr("복사", "Copy"), #selector(NSText.copy(_:)), "c"),
                                      (tr("붙여넣기", "Paste"), #selector(NSText.paste(_:)), "v"),
                                      (tr("모두 선택", "Select All"), #selector(NSText.selectAll(_:)), "a")] {
            editMenu.addItem(NSMenuItem(title: title, action: selector, keyEquivalent: key))
        }
        editItem.submenu = editMenu
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    @objc private func newMask() { store.add(); showControls() }
    @objc private func toggleVisibility() { store.toggleVisibility() }
    @objc private func toggleLock() { store.setAllLocked(!store.allLocked) }
    @objc private func solidify() { store.setAllSolid() }
    @objc private func screensChanged() { store.recoverToScreens() }
    @objc private func selectMask(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? UUID { store.select(id) }
        showControls()
    }
}
