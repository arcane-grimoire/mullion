import Foundation

/// A colour as a script names it: by what it's for, or outright.
public enum Paint: Equatable, Sendable {
    public enum Role: String, Sendable { case primary, secondary, accent, success, warning, danger, background }
    case role(Role)
    case rgba(red: Double, green: Double, blue: Double, alpha: Double)

    public init?(_ text: String) {
        if let role = Role(rawValue: text) { self = .role(role); return }
        guard text.hasPrefix("#") else { return nil }
        let hex = text.dropFirst()
        guard hex.count == 6 || hex.count == 8, hex.allSatisfy(\.isHexDigit), let value = UInt64(hex, radix: 16) else { return nil }
        let full = hex.count == 6 ? value << 8 | 0xff : value
        func part(_ shift: UInt64) -> Double { Double(full >> shift & 0xff) / 255 }
        self = .rgba(red: part(24), green: part(16), blue: part(8), alpha: part(0))
    }
}

public enum TextStyle: String, Sendable { case title, headline, body, caption }
public enum Alignment: String, Sendable { case start, center, end }

/// One piece of a panel, as Mullion draws it.
public struct Node: Equatable, Identifiable, Sendable {
    public struct Stack: Equatable, Sendable {
        public var spacing: Double?
        public var align: Alignment
        public var children: [Node]
    }

    public enum Content: Equatable, Sendable {
        case column(Stack), row(Stack), list(Stack)
        case text(String, TextStyle)
        case button(title: String, disabled: Bool, prominent: Bool)
        case textField(value: String, placeholder: String)
        case symbol(name: String, label: String?)
        case divider, spacer
        case drawing(Drawing)
    }

    public var id: String
    public var content: Content
    public var padding: Double?
    public var width: Double?
    public var height: Double?
    public var color: Paint?
    /// The names of the handlers the script gave it, such as `onClick`.
    public var events: Set<String>

    public var children: [Node] {
        switch content {
        case .column(let s), .row(let s), .list(let s): s.children
        default: []
        }
    }

    /// This piece and every piece in it.
    public var all: [Node] { [self] + children.flatMap(\.all) }
}

/// A piece as it arrives from the script. A kind this Mullion doesn't know is left out.
struct RawNode: Decodable {
    var id: String
    var type: String
    var events: [String]
    var children: [RawNode]?
    var spacing, padding, width, height: Double?
    var align, color, style, text, title, value, placeholder, name, label: String?
    var disabled, prominent: Bool?
    var shapes: [RawShape]?

    func node() throws -> Node? {
        let content: Node.Content
        var width = width, height = height
        switch type {
        case "column", "row", "list":
            let stack = Node.Stack(spacing: spacing, align: align.flatMap(Alignment.init) ?? .start,
                                   children: try (children ?? []).compactMap { try $0.node() })
            content = type == "column" ? .column(stack) : type == "row" ? .row(stack) : .list(stack)
        case "text": content = .text(text ?? "", style.flatMap(TextStyle.init) ?? .body)
        case "button": content = .button(title: title ?? "", disabled: disabled ?? false, prominent: prominent ?? false)
        case "textField": content = .textField(value: value ?? "", placeholder: placeholder ?? "")
        case "symbol": content = .symbol(name: name ?? "", label: label)
        case "divider": content = .divider
        case "spacer": content = .spacer
        case "drawing":
            guard let w = width, let h = height, w > 0, h > 0 else { throw MullionError("A drawing needs a width and a height") }
            guard let label, !label.isEmpty else { throw MullionError("A drawing needs a label, for VoiceOver") }
            content = .drawing(Drawing(width: w, height: h, label: label, shapes: (shapes ?? []).compactMap(\.shape)))
            (width, height) = (nil, nil)
        default: return nil
        }
        return Node(id: id, content: content, padding: padding, width: width, height: height,
                    color: color.flatMap(Paint.init), events: Set(events))
    }
}
