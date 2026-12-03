import Foundation

/// A drawing surface: shapes drawn in order, in points from its top-left.
public struct Drawing: Equatable, Sendable {
    public struct Shape: Equatable, Sendable {
        public enum Form: Equatable, Sendable {
            case rect(x: Double, y: Double, width: Double, height: Double, radius: Double)
            case circle(x: Double, y: Double, radius: Double)
            case line(x: Double, y: Double, x2: Double, y2: Double)
            case label(x: Double, y: Double, text: String)
        }

        public var form: Form
        /// A shape with an id can be clicked.
        public var id: String?
        public var label: String?
        public var fill: Paint?
        public var stroke: Paint?
        public var lineWidth: Double

        /// Whether a click at x, y lands on it. Lines and text can't be clicked.
        public func contains(x px: Double, y py: Double) -> Bool {
            switch form {
            case .rect(let x, let y, let w, let h, _): px >= x && px <= x + w && py >= y && py <= y + h
            case .circle(let x, let y, let r): (px - x) * (px - x) + (py - y) * (py - y) <= r * r
            case .line, .label: false
            }
        }
    }

    public var width: Double
    public var height: Double
    public var label: String
    public var shapes: [Shape]

    /// The id of the topmost clickable shape at x, y.
    public func shape(atX x: Double, y: Double) -> String? {
        shapes.last { $0.id != nil && $0.contains(x: x, y: y) }?.id
    }
}

struct RawShape: Decodable {
    var type: String
    var x, y, x2, y2, width, height, radius, lineWidth: Double?
    var id, label, text, fill, stroke: String?

    var shape: Drawing.Shape? {
        guard let x, let y else { return nil }
        let form: Drawing.Shape.Form
        switch type {
        case "rect":
            guard let width, let height else { return nil }
            form = .rect(x: x, y: y, width: width, height: height, radius: radius ?? 0)
        case "circle":
            guard let radius else { return nil }
            form = .circle(x: x, y: y, radius: radius)
        case "line":
            guard let x2, let y2 else { return nil }
            form = .line(x: x, y: y, x2: x2, y2: y2)
        case "label": form = .label(x: x, y: y, text: text ?? "")
        default: return nil
        }
        return Drawing.Shape(form: form, id: id, label: label, fill: fill.flatMap(Paint.init),
                             stroke: stroke.flatMap(Paint.init), lineWidth: lineWidth ?? 1)
    }
}
