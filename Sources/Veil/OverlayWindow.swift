import AppKit

@MainActor
final class OverlayWindow: NSPanel {
    let maskID: UUID
    private let canvas: OverlayCanvas
    private let effectWindow: BackdropWindow

    init(mask: Mask, store: MaskStore, showControls: @escaping () -> Void) {
        maskID = mask.id
        canvas = OverlayCanvas(mask: mask, store: store, showControls: showControls)
        effectWindow = BackdropWindow(frame: mask.frame)
        super.init(contentRect: mask.frame, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        title = mask.name
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        // Stay above ordinary, floating, and full-screen application windows.
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications, .stationary, .ignoresCycle]
        sharingType = .readOnly
        animationBehavior = .none
        minSize = MaskGeometry.minimumSize
        acceptsMouseMovedEvents = true
        contentView = canvas
        appearance = NSAppearance(named: .darkAqua)
        addChildWindow(effectWindow, ordered: .below)
        apply(mask, selected: true, visible: true)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func close() {
        removeChildWindow(effectWindow)
        effectWindow.close()
        super.close()
    }

    var appliedBlurStrength: CGFloat { effectWindow.alphaValue }
    var isBackdropVisible: Bool { effectWindow.isVisible }

    func apply(_ mask: Mask, selected: Bool, visible: Bool) {
        title = mask.name
        if frame != mask.frame { setFrame(mask.frame, display: true) }
        if effectWindow.frame != mask.frame { effectWindow.setFrame(mask.frame, display: true) }
        effectWindow.applyShape(mask.shape)
        effectWindow.alphaValue = mask.blurStrength
        ignoresMouseEvents = mask.isLocked
        canvas.configure(mask, selected: selected)
        if visible {
            if !isVisible { orderFrontRegardless() }
        } else if isVisible {
            orderOut(nil)
        }
        // Order the child after the parent: bringing a parent forward can restore its children.
        if visible && mask.mode == .blur && mask.blurStrength > 0 {
            if !effectWindow.isVisible { effectWindow.orderFrontRegardless() }
        } else if effectWindow.isVisible {
            effectWindow.orderOut(nil)
        }
    }
}

@MainActor
private final class BackdropWindow: NSPanel {
    private let backdrop: BackdropView
    private var appliedShape: MaskShape?
    private var appliedSize = NSSize.zero

    init(frame: NSRect) {
        backdrop = BackdropView(frame: NSRect(origin: .zero, size: frame.size))
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .canJoinAllApplications, .stationary, .ignoresCycle]
        sharingType = .readOnly
        animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
        backdrop.material = .underWindowBackground
        backdrop.blendingMode = .behindWindow
        backdrop.state = .active
        contentView = backdrop
    }

    func applyShape(_ shape: MaskShape) {
        guard shape != appliedShape || frame.size != appliedSize else { return }
        appliedShape = shape
        appliedSize = frame.size
        if shape == .circle {
            backdrop.maskImage = NSImage(size: frame.size, flipped: false) { rect in
                NSColor.white.setFill()
                NSBezierPath(ovalIn: rect).fill()
                return true
            }
        } else {
            backdrop.maskImage = nil
        }
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
private final class BackdropView: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
private final class TintView: NSView {
    var color = NSColor.clear { didSet { needsDisplay = true } }
    var shape: MaskShape = .rectangle { didSet { needsDisplay = true } }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        if shape == .circle { NSBezierPath(ovalIn: bounds).fill() }
        else { bounds.fill() }
    }
}

@MainActor
private final class ChromeView: NSView {
    var label = ""
    var selected = false
    var hovered = false
    var shape: MaskShape = .rectangle
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let accent = NSColor(srgbRed: 0.55, green: 0.94, blue: 0.78, alpha: 1)
        accent.withAlphaComponent(selected || hovered ? 0.95 : 0.35).setStroke()
        let outline = shape == .circle
            ? NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1))
            : NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        outline.lineWidth = 2
        outline.stroke()
        if selected || hovered {
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: NSColor.white
            ]
            let text = "\(label)  ·  \(tr("드래그하여 이동", "Drag to move"))"
            let size = (text as NSString).size(withAttributes: attributes)
            if bounds.width > size.width + 32 {
                let capsule = NSRect(x: shape == .circle ? bounds.midX - (size.width + 20) / 2 : 10,
                                     y: shape == .circle ? bounds.midY - 12 : bounds.height - 34,
                                     width: size.width + 20, height: 24)
                NSColor.black.withAlphaComponent(0.65).setFill()
                NSBezierPath(roundedRect: capsule, xRadius: 5, yRadius: 5).fill()
                (text as NSString).draw(at: NSPoint(x: capsule.minX + 10, y: capsule.minY + 5),
                                        withAttributes: attributes)
            }
            accent.setFill()
            for point in [NSPoint(x: 1, y: 1), NSPoint(x: bounds.width - 6, y: 1),
                          NSPoint(x: 1, y: bounds.height - 6),
                          NSPoint(x: bounds.width - 6, y: bounds.height - 6)] {
                NSRect(origin: point, size: NSSize(width: 5, height: 5)).fill()
            }
        }
    }
}

@MainActor
private final class OverlayCanvas: NSView {
    private var mask: Mask
    private weak var store: MaskStore?
    private let showControls: () -> Void
    private let tint = TintView()
    private let chrome = ChromeView()
    private var tracking: NSTrackingArea?
    private var dragOrigin = NSPoint.zero
    private var originalFrame = NSRect.zero
    private var dragEdges: ResizeEdges = []

    init(mask: Mask, store: MaskStore, showControls: @escaping () -> Void) {
        self.mask = mask
        self.store = store
        self.showControls = showControls
        super.init(frame: NSRect(origin: .zero, size: mask.frame.size))
        for view in [tint, chrome] {
            view.wantsLayer = true
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
        setAccessibilityElement(true)
        setAccessibilityRole(.group)
        configure(mask, selected: true)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(_ mask: Mask, selected: Bool) {
        self.mask = mask
        let opacity: CGFloat = mask.mode == .solid ? 1 : 0
        tint.color = NSColor(srgbRed: 0.045, green: 0.065, blue: 0.075, alpha: opacity)
        tint.shape = mask.shape
        chrome.label = mask.name
        chrome.selected = selected
        chrome.shape = mask.shape
        chrome.isHidden = mask.isLocked
        chrome.needsDisplay = true
        setAccessibilityLabel("\(mask.name), \(mask.mode.title), \(mask.isLocked ? tr("잠김", "Locked") : tr("이동 및 크기 조절 가능", "Move and resize"))")
        window?.invalidateCursorRects(for: self)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        if let tracking { removeTrackingArea(tracking) }
        let next = NSTrackingArea(rect: .zero,
                                  options: [.activeAlways, .mouseEnteredAndExited, .inVisibleRect],
                                  owner: self)
        addTrackingArea(next)
        tracking = next
        super.updateTrackingAreas()
    }

    override func mouseEntered(with event: NSEvent) {
        chrome.hovered = true
        chrome.needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        chrome.hovered = false
        chrome.needsDisplay = true
    }

    override func resetCursorRects() {
        guard !mask.isLocked else { return }
        addCursorRect(bounds, cursor: .openHand)
        let thickness: CGFloat = 9
        addCursorRect(NSRect(x: 0, y: 0, width: thickness, height: bounds.height), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: bounds.width - thickness, y: 0, width: thickness, height: bounds.height), cursor: .resizeLeftRight)
        addCursorRect(NSRect(x: 0, y: 0, width: bounds.width, height: thickness), cursor: .resizeUpDown)
        addCursorRect(NSRect(x: 0, y: bounds.height - thickness, width: bounds.width, height: thickness), cursor: .resizeUpDown)
        let diagonalA = Self.diagonalCursor("arrow.up.left.and.arrow.down.right")
        let diagonalB = Self.diagonalCursor("arrow.up.right.and.arrow.down.left")
        addCursorRect(NSRect(x: 0, y: 0, width: thickness, height: thickness), cursor: diagonalB)
        addCursorRect(NSRect(x: bounds.width - thickness, y: bounds.height - thickness, width: thickness, height: thickness), cursor: diagonalB)
        addCursorRect(NSRect(x: 0, y: bounds.height - thickness, width: thickness, height: thickness), cursor: diagonalA)
        addCursorRect(NSRect(x: bounds.width - thickness, y: 0, width: thickness, height: thickness), cursor: diagonalA)
    }

    private static func diagonalCursor(_ symbol: String) -> NSCursor {
        guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: tr("크기 조절", "Resize")) else { return .crosshair }
        return NSCursor(image: image, hotSpot: NSPoint(x: image.size.width / 2, y: image.size.height / 2))
    }

    override func mouseDown(with event: NSEvent) {
        guard !mask.isLocked, let window else { return }
        store?.select(mask.id)
        dragOrigin = NSEvent.mouseLocation
        originalFrame = window.frame
        dragEdges = MaskGeometry.edges(at: convert(event.locationInWindow, from: nil), in: bounds)
        if dragEdges.isEmpty { NSCursor.closedHand.push() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !mask.isLocked else { return }
        let point = NSEvent.mouseLocation
        let delta = CGPoint(x: point.x - dragOrigin.x, y: point.y - dragOrigin.y)
        let frame = MaskGeometry.resized(originalFrame, delta: delta, edges: dragEdges, circular: mask.shape == .circle)
        store?.update(mask.id) { $0.frame = frame }
    }

    override func mouseUp(with event: NSEvent) {
        if dragEdges.isEmpty { NSCursor.pop() }
        store?.saveNow()
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        let actions: [(String, Selector)] = [
            (tr("설정 패널 열기", "Open Controls"), #selector(openControls)),
            (tr("새 가림창 추가", "Add Another Mask"), #selector(addMask)),
            (mask.mode == .blur ? tr("완전 가림으로 변경", "Switch to Solid Cover") : tr("블러로 변경", "Switch to Blur"), #selector(toggleMode)),
            (tr("위치 잠금 · 뒤의 앱 클릭 허용", "Lock & Allow Clicks Through"), #selector(lock)),
            (tr("가림창 복제", "Duplicate Mask"), #selector(duplicate)),
            (tr("이 가림창 삭제", "Delete This Mask"), #selector(remove))
        ]
        for (title, action) in actions {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            menu.addItem(item)
        }
        return menu
    }

    @objc private func openControls() { store?.select(mask.id); showControls() }
    @objc private func addMask() { store?.add() }
    @objc private func toggleMode() { store?.update(mask.id) { $0.mode = $0.mode == .blur ? .solid : .blur } }
    @objc private func lock() { store?.update(mask.id) { $0.isLocked = true } }
    @objc private func duplicate() { store?.duplicate(mask.id) }
    @objc private func remove() { store?.remove(mask.id) }
}
