import AppKit
import Combine

@MainActor
final class MaskStore: ObservableObject {
    @Published private(set) var masks: [Mask] = []
    @Published var selectedID: UUID?
    @Published private(set) var isVisible = true
    @Published var shortcutMessage: String?
    var onChange: (() -> Void)?

    private let defaults: UserDefaults
    private let storageKey = "veil.masks.v1"
    private var saveTimer: Timer?

    var selected: Mask? { masks.first { $0.id == selectedID } }
    var allLocked: Bool { !masks.isEmpty && masks.allSatisfy(\.isLocked) }

    init(defaults: UserDefaults = .standard, screens: [CGRect]? = nil) {
        self.defaults = defaults
        let screenFrames = screens ?? NSScreen.screens.map(\.visibleFrame)
        if let data = defaults.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([Mask].self, from: data) {
            var seen = Set<UUID>()
            masks = saved.filter { seen.insert($0.id).inserted }.map { mask in
                var result = mask
                result.sanitize(in: screenFrames)
                return result
            }
        }
        selectedID = masks.first?.id
        // Visibility is intentionally session-only; a hidden state must not silently persist.
    }

    @discardableResult
    func add(on screen: CGRect? = nil) -> UUID {
        let available = screen ?? NSScreen.screens.first(where: {
            NSMouseInRect(NSEvent.mouseLocation, $0.frame, false)
        })?.visibleFrame ?? NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1280, height: 800)
        let offset = CGFloat(masks.count % 5) * 24
        var mask = Mask(name: nextName(), frame: CGRect(
            x: available.midX - 180 + offset,
            y: available.midY - 100 - offset,
            width: 360, height: 200
        ))
        mask.sanitize(in: [available])
        masks.append(mask)
        selectedID = mask.id
        isVisible = true
        changed()
        return mask.id
    }

    func update(_ id: UUID, _ mutation: (inout Mask) -> Void) {
        guard let index = masks.firstIndex(where: { $0.id == id }) else { return }
        mutation(&masks[index])
        masks[index].blurStrength = masks[index].blurStrength.isFinite
            ? min(max(masks[index].blurStrength, 0), 1) : 0.1
        changed()
    }

    func select(_ id: UUID) {
        selectedID = id
        onChange?()
    }

    func setShape(_ id: UUID, to shape: MaskShape) {
        update(id) {
            $0.shape = shape
            if shape == .circle { $0.frame = MaskGeometry.squared($0.frame) }
        }
    }

    func duplicate(_ id: UUID) {
        guard var mask = masks.first(where: { $0.id == id }) else { return }
        mask.id = UUID()
        mask.name = nextName()
        mask.frame = mask.frame.offsetBy(dx: 24, dy: -24)
        mask.isLocked = false
        mask.sanitize(in: NSScreen.screens.map(\.visibleFrame))
        masks.append(mask)
        selectedID = mask.id
        isVisible = true
        changed()
    }

    func remove(_ id: UUID) {
        masks.removeAll { $0.id == id }
        if selectedID == id { selectedID = masks.first?.id }
        changed()
    }

    func toggleVisibility() {
        guard !masks.isEmpty else { return }
        isVisible.toggle()
        onChange?()
    }

    func setAllLocked(_ locked: Bool) {
        for index in masks.indices { masks[index].isLocked = locked }
        changed()
    }

    func setAllSolid() {
        for index in masks.indices { masks[index].mode = .solid }
        isVisible = true
        changed()
    }

    func recoverToScreens() {
        let screens = NSScreen.screens.map(\.visibleFrame)
        for index in masks.indices { masks[index].sanitize(in: screens) }
        changed()
    }

    func saveNow() {
        saveTimer?.invalidate()
        saveTimer = nil
        if let data = try? JSONEncoder().encode(masks) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private func nextName() -> String {
        var number = 1
        while masks.contains(where: { $0.name == L10n.maskName(number) }) { number += 1 }
        return L10n.maskName(number)
    }

    private func changed() {
        onChange?()
        saveTimer?.invalidate()
        saveTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.saveNow() }
        }
    }
}
