import AppKit
import Testing
@testable import Veil

@Test func resizePreservesOppositeCornerAtMinimumSize() {
    let frame = CGRect(x: 200, y: 150, width: 360, height: 200)
    let result = MaskGeometry.resized(frame, delta: CGPoint(x: 500, y: 500), edges: [.left, .bottom])
    #expect(result.width == 96)
    #expect(result.height == 64)
    #expect(result.maxX == frame.maxX)
    #expect(result.maxY == frame.maxY)
}

@Test func resizeAndMoveAcrossNegativeCoordinateMonitor() {
    let frame = CGRect(x: -1200, y: 100, width: 360, height: 200)
    let moved = MaskGeometry.resized(frame, delta: CGPoint(x: -100, y: 40), edges: [])
    #expect(moved == CGRect(x: -1300, y: 140, width: 360, height: 200))
    let resized = MaskGeometry.resized(frame, delta: CGPoint(x: 100, y: -500), edges: [.right, .top])
    #expect(resized == CGRect(x: -1200, y: 100, width: 460, height: 64))
}

@Test func recoversDisconnectedMonitorButKeepsConnectedMonitor() {
    let main = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let other = CGRect(x: -1920, y: 0, width: 1920, height: 1080)
    let mask = CGRect(x: -1500, y: 100, width: 400, height: 250)
    #expect(MaskGeometry.restored(mask, in: [main, other]) == mask)
    let recovered = MaskGeometry.restored(mask, in: [main])
    #expect(main.contains(recovered))
    #expect(recovered.size == mask.size)
}

@Test func invalidFramesAndOversizedMasksRecover() {
    let screen = CGRect(x: 0, y: 25, width: 800, height: 600)
    let invalid = CGRect(x: CGFloat.nan, y: 0, width: -20, height: 80)
    #expect(screen.contains(MaskGeometry.restored(invalid, in: [screen])))
    #expect(MaskGeometry.restored(CGRect(x: -100, y: -100, width: 5000, height: 5000), in: [screen]) == screen)
}

@Test func hitTestingIdentifiesCornersAndInterior() {
    let bounds = CGRect(x: 0, y: 0, width: 360, height: 200)
    #expect(MaskGeometry.edges(at: CGPoint(x: 2, y: 198), in: bounds) == [.left, .top])
    #expect(MaskGeometry.edges(at: CGPoint(x: 358, y: 2), in: bounds) == [.right, .bottom])
    #expect(MaskGeometry.edges(at: CGPoint(x: 100, y: 100), in: bounds).isEmpty)
}

@Test @MainActor func settingsSurviveRelaunchAndVisibilityResets() {
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let store = MaskStore(defaults: defaults, screens: [screen])
    let id = store.add(on: screen)
    store.update(id) { $0.mode = .solid; $0.isLocked = true; $0.blurStrength = 0.7 }
    store.toggleVisibility()
    store.saveNow()

    let restored = MaskStore(defaults: defaults, screens: [screen])
    #expect(restored.masks == store.masks)
    #expect(restored.isVisible)
    #expect(restored.allLocked)
    #expect(restored.selectedID == id)
}

@Test @MainActor func corruptSettingsRecoverAndSolidModeShowsMasks() {
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(Data("invalid json".utf8), forKey: "veil.masks.v1")
    let store = MaskStore(defaults: defaults, screens: [CGRect(x: 0, y: 0, width: 1440, height: 900)])
    #expect(store.masks.isEmpty)
    store.add()
    store.add()
    store.toggleVisibility()
    store.setAllSolid()
    #expect(store.isVisible)
    #expect(store.masks.allSatisfy { $0.mode == .solid })
    store.update(store.masks[0].id) { $0.blurStrength = .nan }
    #expect(store.masks[0].blurStrength == 0.1)
    store.saveNow()
}

@Test @MainActor func duplicateAndDeletionKeepValidSelection() {
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = MaskStore(defaults: defaults)
    let id = store.add()
    store.update(id) { $0.isLocked = true; $0.mode = .solid }
    store.duplicate(id)
    #expect(store.masks.count == 2)
    #expect(store.masks[0].id != store.masks[1].id)
    #expect(store.masks[0].name != store.masks[1].name)
    #expect(store.masks[1].mode == .solid)
    #expect(!store.masks[1].isLocked)
    store.remove(store.masks[1].id)
    #expect(store.selectedID == id)
    store.remove(id)
    #expect(store.selectedID == nil)
    #expect(!store.allLocked)
    store.saveNow()
}

@Test @MainActor func overlayUsesTopLevelAndLocksWithoutHiding() {
    _ = NSApplication.shared
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = MaskStore(defaults: defaults)
    let id = store.add()
    var mask = store.masks.first { $0.id == id }!
    let window = OverlayWindow(mask: mask, store: store, showControls: {})
    defer { window.close(); store.saveNow() }
    #expect(window.level == .screenSaver)
    #expect(window.collectionBehavior.contains(.fullScreenAuxiliary))
    #expect(window.collectionBehavior.contains(.canJoinAllSpaces))
    #expect(window.sharingType == .readOnly)
    #expect(!window.canBecomeKey)
    #expect(window.isVisible)
    #expect(window.isBackdropVisible)
    #expect(abs(window.appliedBlurStrength - 0.1) < 0.001)
    mask.blurStrength = 0
    window.apply(mask, selected: true, visible: true)
    #expect(!window.isBackdropVisible)
    mask.blurStrength = 0.1
    window.apply(mask, selected: true, visible: true)
    #expect(window.isBackdropVisible)
    #expect(abs(window.appliedBlurStrength - 0.1) < 0.001)
    mask.isLocked = true
    mask.mode = .solid
    window.apply(mask, selected: false, visible: true)
    #expect(window.ignoresMouseEvents)
    #expect(window.isVisible)
    #expect(!window.isBackdropVisible)
    window.apply(mask, selected: false, visible: false)
    #expect(!window.isVisible)
    #expect(!window.isBackdropVisible)
}

@Test func circlesStayCircularWhenResizedAndRestore() {
    let frame = CGRect(x: 200, y: 150, width: 200, height: 200)
    let resized = MaskGeometry.resized(frame, delta: CGPoint(x: -500, y: 100), edges: [.right, .top], circular: true)
    #expect(resized.width == resized.height)
    #expect(resized.width == 96)
    #expect(resized.origin == frame.origin)
    let side = MaskGeometry.resized(frame, delta: CGPoint(x: -50, y: 0), edges: .left, circular: true)
    #expect(side.width == 250)
    #expect(side.height == 250)
    #expect(side.maxX == frame.maxX)
    #expect(side.midY == frame.midY)
}

@Test @MainActor func maskCreationHasNoApplicationLimit() {
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = MaskStore(defaults: defaults)
    for _ in 0..<150 { store.add() }
    #expect(store.masks.count == 150)
    #expect(Set(store.masks.map(\.id)).count == 150)
    #expect(Set(store.masks.map(\.name)).count == 150)
    #expect(store.masks.allSatisfy { $0.blurStrength == 0.1 })
    store.saveNow()
    #expect(MaskStore(defaults: defaults).masks.count == 150)
}

@Test func oldDarkTintSettingsMigrateToLightBlur() throws {
    let mask = Mask(name: "기존 가림창", frame: CGRect(x: 100, y: 100, width: 300, height: 200))
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(mask)) as? [String: Any])
    json.removeValue(forKey: "blurStrength")
    json.removeValue(forKey: "shape")
    json["density"] = 0.95
    let migrated = try JSONDecoder().decode(Mask.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(migrated.blurStrength == 0.1)
    #expect(migrated.shape == .rectangle)
    #expect(migrated.id == mask.id)
    #expect(migrated.frame == mask.frame)
}

@Test @MainActor func circularSolidCoverHasTransparentCornersAndOpaqueCenter() throws {
    _ = NSApplication.shared
    let suite = "VeilTests.\(UUID())"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = MaskStore(defaults: defaults)
    let id = store.add()
    store.setShape(id, to: .circle)
    store.update(id) { $0.mode = .solid; $0.isLocked = true }
    let mask = try #require(store.selected)
    #expect(mask.frame.width == mask.frame.height)
    let window = OverlayWindow(mask: mask, store: store, showControls: {})
    defer { window.close(); store.saveNow() }
    window.apply(mask, selected: false, visible: true)
    let view = try #require(window.contentView)
    let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
    view.cacheDisplay(in: view.bounds, to: bitmap)
    let corner = try #require(bitmap.colorAt(x: 0, y: 0))
    let center = try #require(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2))
    #expect(corner.alphaComponent < 0.01)
    #expect(center.alphaComponent > 0.99)
    #expect(!window.isBackdropVisible)
}
