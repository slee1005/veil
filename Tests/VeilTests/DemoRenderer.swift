import AppKit
import SwiftUI
import Testing
@testable import Veil

@Test(.enabled(if: ProcessInfo.processInfo.environment["VEIL_DEMO_OUTPUT"] != nil))
@MainActor func renderDemoFixtures() throws {
    let path = try #require(ProcessInfo.processInfo.environment["VEIL_DEMO_OUTPUT"])
    try DemoRenderer.render(to: URL(fileURLWithPath: path))
}

/// Renders only synthetic fixtures. Never records the user's display or loads their settings.
@MainActor
enum DemoRenderer {
    static func render(to directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suite = "Veil.Demo.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let store = MaskStore(defaults: defaults, screens: [screen])
        let first = store.add(on: screen)
        store.update(first) { $0.name = "Account details" }
        try snapshot(store, name: "01-place", to: directory)
        store.update(first) { $0.blurStrength = 0.8 }
        try snapshot(store, name: "02-strong", to: directory)
        store.update(first) { $0.blurStrength = 0.1 }
        try snapshot(store, name: "03-light", to: directory)
        let second = store.add(on: screen)
        store.update(second) { $0.name = "Payment reference" }
        let third = store.add(on: screen)
        store.update(third) { $0.name = "Profile" }
        try snapshot(store, name: "04-multiple", to: directory)
        store.setShape(third, to: .circle)
        try snapshot(store, name: "05-circle", to: directory)
        store.select(second)
        store.update(second) { $0.mode = .solid }
        try snapshot(store, name: "06-solid", to: directory)
        store.setAllLocked(true)
        try snapshot(store, name: "07-locked", to: directory)
    }

    private static func snapshot(_ store: MaskStore, name: String, to directory: URL) throws {
        let view = ControlView(store: store, finishPlacement: {}, snapshotMode: true)
            .frame(width: 440, height: 800)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "VeilDemo", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to render \(name)"])
        }
        try png.write(to: directory.appendingPathComponent("\(name).png"))
        print("Rendered \(name).png")
    }
}
