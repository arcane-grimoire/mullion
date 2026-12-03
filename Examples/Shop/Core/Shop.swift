import Foundation
import Mullion

/// The example app's own values: what matters is held here, saved, and undoable. Mullion knows nothing about it.
@MainActor
public final class Shop {
    public struct Item: Sendable {
        public var id, name, shelf: String
        public var price: Int
    }

    public static let items = [
        Item(id: "sword", name: "Sword", shelf: "weapons", price: 10),
        Item(id: "bow", name: "Bow", shelf: "weapons", price: 15),
        Item(id: "dagger", name: "Dagger", shelf: "weapons", price: 3),
        Item(id: "rope", name: "Rope", shelf: "supplies", price: 2),
        Item(id: "lantern", name: "Lantern", shelf: "supplies", price: 5),
        Item(id: "rations", name: "Rations", shelf: "supplies", price: 1),
    ]

    public private(set) var gold = 50
    public private(set) var owned: [String] = []
    public let undoManager = UndoManager()
    /// Called after any change, undo included.
    public var onChange: () -> Void = {}

    public init() { undoManager.groupsByEvent = false }

    /// Buys everything named, as one change; throws, buying nothing, if there isn't the gold.
    public func buy(_ ids: [String]) throws {
        let bought = try ids.map { id in
            guard let item = Self.items.first(where: { $0.id == id }) else { throw MullionError("There is no \(id) for sale") }
            return item
        }
        let cost = bought.reduce(0) { $0 + $1.price }
        guard cost <= gold else { throw MullionError("That costs \(cost) gold and there is \(gold)") }
        undoManager.beginUndoGrouping()
        set(gold: gold - cost, owned: owned + ids)
        undoManager.setActionName("Purchase")
        undoManager.endUndoGrouping()
    }

    public func undo() { if undoManager.canUndo { undoManager.undo() } }
    public func redo() { if undoManager.canRedo { undoManager.redo() } }

    private func set(gold: Int, owned: [String]) {
        let (oldGold, oldOwned) = (self.gold, self.owned)
        undoManager.registerUndo(withTarget: self) { shop in
            MainActor.assumeIsolated { shop.set(gold: oldGold, owned: oldOwned) }
        }
        (self.gold, self.owned) = (gold, owned)
        onChange()
    }

    /// A script with the shop's functions offered to it and its panel's source loaded.
    public func script() throws -> Script {
        let script = try Script()
        script.offer("shop") { [unowned self] _ in
            .object([
                "gold": .number(Double(gold)),
                "owned": .array(owned.map(Value.string)),
                "items": .array(Self.items.map {
                    .object(["id": .string($0.id), "name": .string($0.name), "shelf": .string($0.shelf),
                             "price": .number(Double($0.price))])
                }),
            ])
        }
        script.offer("buy", changes: true) { [unowned self] arguments in
            try buy(arguments.first?.array?.compactMap(\.string) ?? [])
            return .null
        }
        for name in ["shop", "sheet"] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "js") else { throw MullionError("\(name).js is missing") }
            try script.load(String(contentsOf: url, encoding: .utf8), name: "\(name).js")
        }
        onChange = { [weak script] in script?.refresh() }
        return script
    }
}
