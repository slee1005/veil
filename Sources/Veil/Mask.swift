import AppKit

enum MaskMode: String, Codable, CaseIterable {
    case blur, solid

    var title: String { self == .blur ? tr("블러", "Blur") : tr("완전 가림", "Solid Cover") }
    var symbol: String { self == .blur ? "drop.halffull" : "rectangle.fill" }
}

enum MaskShape: String, Codable, CaseIterable {
    case rectangle, circle
    var title: String { self == .rectangle ? tr("사각형", "Rectangle") : tr("원형", "Circle") }
    var symbol: String { self == .rectangle ? "rectangle" : "circle" }
}

struct Mask: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var frame: CGRect
    var mode: MaskMode = .blur
    var shape: MaskShape = .rectangle
    /// Compositor opacity of the blur, independent of the opaque cover and editing handles.
    var blurStrength: Double = 0.1
    var isLocked = false

    private enum CodingKeys: String, CodingKey {
        case id, name, frame, mode, shape, blurStrength, isLocked
    }

    init(name: String, frame: CGRect) {
        self.name = name
        self.frame = frame
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        frame = try container.decode(CGRect.self, forKey: .frame)
        mode = try container.decodeIfPresent(MaskMode.self, forKey: .mode) ?? .blur
        shape = try container.decodeIfPresent(MaskShape.self, forKey: .shape) ?? .rectangle
        // Legacy tint density doesn't represent blur strength; migrate it to the mild default.
        blurStrength = try container.decodeIfPresent(Double.self, forKey: .blurStrength) ?? 0.1
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
    }

    mutating func sanitize(in screens: [CGRect]) {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            name = tr("가림창", "Mask")
        }
        blurStrength = blurStrength.isFinite ? min(max(blurStrength, 0), 1) : 0.1
        frame = MaskGeometry.restored(frame, in: screens)
        if shape == .circle { frame = MaskGeometry.squared(frame) }
    }
}

struct ResizeEdges: OptionSet {
    let rawValue: Int
    static let left = Self(rawValue: 1)
    static let right = Self(rawValue: 2)
    static let bottom = Self(rawValue: 4)
    static let top = Self(rawValue: 8)
}

enum MaskGeometry {
    static let minimumSize = CGSize(width: 96, height: 64)

    static func resized(_ frame: CGRect, delta: CGPoint, edges: ResizeEdges, circular: Bool = false) -> CGRect {
        guard !edges.isEmpty else {
            return frame.offsetBy(dx: delta.x, dy: delta.y)
        }
        if circular {
            var changes: [CGFloat] = []
            if edges.contains(.left) { changes.append(-delta.x) }
            else if edges.contains(.right) { changes.append(delta.x) }
            if edges.contains(.bottom) { changes.append(-delta.y) }
            else if edges.contains(.top) { changes.append(delta.y) }
            let change = changes.reduce(0, +) / CGFloat(max(1, changes.count))
            let side = max(minimumSize.width, frame.width + change)
            let x = edges.contains(.left) ? frame.maxX - side
                : edges.contains(.right) ? frame.minX : frame.midX - side / 2
            let y = edges.contains(.bottom) ? frame.maxY - side
                : edges.contains(.top) ? frame.minY : frame.midY - side / 2
            return CGRect(x: x, y: y, width: side, height: side)
        }
        var result = frame
        if edges.contains(.left) {
            result.origin.x = min(frame.minX + delta.x, frame.maxX - minimumSize.width)
            result.size.width = frame.maxX - result.minX
        } else if edges.contains(.right) {
            result.size.width = max(minimumSize.width, frame.width + delta.x)
        }
        if edges.contains(.bottom) {
            result.origin.y = min(frame.minY + delta.y, frame.maxY - minimumSize.height)
            result.size.height = frame.maxY - result.minY
        } else if edges.contains(.top) {
            result.size.height = max(minimumSize.height, frame.height + delta.y)
        }
        return result
    }

    static func squared(_ frame: CGRect) -> CGRect {
        let side = min(frame.width, frame.height)
        return CGRect(x: frame.midX - side / 2, y: frame.midY - side / 2, width: side, height: side)
    }

    static func edges(at point: CGPoint, in bounds: CGRect, threshold: CGFloat = 9) -> ResizeEdges {
        var edges: ResizeEdges = []
        if point.x < bounds.minX + threshold { edges.insert(.left) }
        else if point.x > bounds.maxX - threshold { edges.insert(.right) }
        if point.y < bounds.minY + threshold { edges.insert(.bottom) }
        else if point.y > bounds.maxY - threshold { edges.insert(.top) }
        return edges
    }

    static func restored(_ frame: CGRect, in screens: [CGRect]) -> CGRect {
        guard let primary = screens.first else { return frame }
        let values = [frame.origin.x, frame.origin.y, frame.width, frame.height]
        guard values.allSatisfy(\.isFinite), frame.width > 0, frame.height > 0 else {
            return CGRect(x: primary.midX - 180, y: primary.midY - 110, width: 360, height: 220)
        }
        // Retain masks on a connected monitor; recover completely off-screen masks after undocking.
        let screen = screens.max { a, b in
            intersectionArea(frame, a) < intersectionArea(frame, b)
        } ?? primary
        let target = intersectionArea(frame, screen) > 0 ? screen : primary
        let width = min(max(minimumSize.width, frame.width), target.width)
        let height = min(max(minimumSize.height, frame.height), target.height)
        return CGRect(
            x: min(max(frame.minX, target.minX), target.maxX - width),
            y: min(max(frame.minY, target.minY), target.maxY - height),
            width: width, height: height
        )
    }

    private static func intersectionArea(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let rect = a.intersection(b)
        return rect.isNull ? 0 : rect.width * rect.height
    }
}
