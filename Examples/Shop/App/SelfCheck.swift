import AppKit
import Mullion
import ShopCore

/// With MULLION_CHECK=folder, drives the running app with its own events, checks that typing keeps the cursor and
/// that clicks reach the script, writes pictures of the window there, and quits.
@MainActor
enum SelfCheck {
    static func run(into folder: String) {
        Task { @MainActor in
            var failures = 0
            @MainActor func expect(_ ok: Bool, _ what: String) {
                print(ok ? "ok    \(what)" : "FAIL  \(what)")
                if !ok { failures += 1 }
            }
            @MainActor func pause() async { try? await Task.sleep(for: .milliseconds(400)) }
            await pause(); await pause()
            let model = Model.shared
            guard let window = NSApp.windows.first(where: { $0.title == "Shop" }), let content = window.contentView else {
                print("FAIL  no window"); exit(1)
            }
            window.makeKeyAndOrderFront(nil)

            @MainActor func find<T: NSView>(_ type: T.Type, in view: NSView) -> T? {
                if let view = view as? T { return view }
                return view.subviews.lazy.compactMap { find(type, in: $0) }.first
            }
            @MainActor func snapshot(_ name: String) {
                guard let frame = content.superview, let picture = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
                frame.cacheDisplay(in: frame.bounds, to: picture)
                try? picture.representation(using: .png, properties: [:])?
                    .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
            }
            @MainActor func key(_ characters: String, code: UInt16 = 0) async {
                for type in [NSEvent.EventType.keyDown, .keyUp] {
                    if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                    windowNumber: window.windowNumber, context: nil, characters: characters,
                                                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code) {
                        window.sendEvent(event)
                    }
                }
                await pause()
            }
            @MainActor func search() -> String {
                model.panel.root?.all.lazy.compactMap { node -> String? in
                    if case .textField(let value, _) = node.content { value } else { nil }
                }.first ?? "?"
            }

            /// Clicks at a point from the window's top-left.
            @MainActor func click(_ x: Double, _ y: Double) async {
                let at = NSPoint(x: x, y: window.frame.height - y)
                for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                    if let event = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                      windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                                                      clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0) {
                        NSApp.postEvent(event, atStart: false)
                    }
                }
                await pause()
            }
            @MainActor func shows(_ text: String) -> Bool {
                model.panel.root?.all.contains { if case .text(let t, _) = $0.content { t == text } else { false } } ?? false
            }

            snapshot("1-open.png")
            guard let field = find(NSTextField.self, in: content) else { print("FAIL  no text field"); exit(1) }
            window.makeFirstResponder(field)
            await pause()
            await key("a")
            await key("d")
            expect(search() == "ad", "typing reaches the script (got \"\(search())\")")
            await key("\u{F702}", code: 123)  // left arrow
            await key("x")
            let editor = field.currentEditor()
            expect(search() == "axd", "typing mid-text goes where the cursor is (got \"\(search())\")")
            expect(editor?.selectedRange.location == 2, "the cursor stays after the typed letter (at \(editor?.selectedRange.location ?? -1))")
            let before = model.panel.revision
            try? model.shop.buy(["rope"])
            await pause()
            expect(model.panel.revision == before + 1, "a change in the app redraws once")
            expect(field.currentEditor() != nil && field.currentEditor()?.selectedRange.location == 2,
                   "that redraw leaves the field focused and the cursor in place")
            await key("y")
            expect(search() == "axyd", "typing carries on there (got \"\(search())\")")
            snapshot("2-typed.png")
            model.shop.undo()
            await pause()
            expect(model.shop.gold == 50, "undo gives the gold back")

            model.panel.change(model.panel.root?.all.first { if case .textField = $0.content { true } else { false } }?.id ?? "", to: "")
            await pause()
            await click(224, 98)  // Supplies, on the drawing
            snapshot("3-supplies.png")
            expect(shows("Rope"), "clicking the drawing changes shelf")
            await click(272, 182)  // the first Add
            snapshot("4-added.png")
            expect(shows("Basket: Rope"), "clicking Add fills the basket")
            await click(258, 375)  // Buy
            expect(model.shop.owned == ["rope"] && model.shop.gold == 48, "clicking Buy buys it")
            await click(96, 528)  // the app's Undo Purchase
            snapshot("5-undone.png")
            expect(model.shop.owned.isEmpty && shows("50 gold"), "clicking Undo gives it back")

            print(failures == 0 ? "All checks passed" : "\(failures) failed")
            exit(failures == 0 ? 0 : 1)
        }
    }
}
