import AppKit
import Mullion
import MullionUI
import ShopCore
import SwiftUI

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
                await comeForward(window)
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

            failures += await checkSheet(into: folder)

            print(failures == 0 ? "All checks passed" : "\(failures) failed")
            exit(failures == 0 ? 0 : 1)
        }
    }

    /// Clicks only count in the front window: a drawing ignores the click that merely brings its window forward.
    private static func comeForward(_ window: NSWindow) async {
        if NSApp.isActive && window.isKeyWindow { return }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        try? await Task.sleep(for: .milliseconds(400))
        if !(NSApp.isActive && window.isKeyWindow) { print("note  the app couldn't come to the front; a click may not count") }
    }

    /// The sheet's pieces, in a window of the check's own.
    private static func checkSheet(into folder: String) async -> Int {
        var failures = 0
        func expect(_ ok: Bool, _ what: String) {
            print(ok ? "ok    \(what)" : "FAIL  \(what)")
            if !ok { failures += 1 }
        }
        func pause() async { try? await Task.sleep(for: .milliseconds(400)) }
        let panel = Model.shared.sheet
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 308, height: 420), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = NSHostingView(rootView: PanelView(panel: panel).frame(width: 308, height: 420))
        window.contentView = content
        window.makeKeyAndOrderFront(nil)
        await pause(); await pause()

        func all<T: NSView>(_ type: T.Type, in view: NSView) -> [T] {
            ((view as? T).map { [$0] } ?? []) + view.subviews.flatMap { all(type, in: $0) }
        }
        func snapshot(_ name: String) {
            guard let frame = content.superview, let picture = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { return }
            frame.cacheDisplay(in: frame.bounds, to: picture)
            try? picture.representation(using: .png, properties: [:])?
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
        }
        func key(_ characters: String, code: UInt16 = 0) async {
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                windowNumber: window.windowNumber, context: nil, characters: characters,
                                                charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code) {
                    window.sendEvent(event)
                }
            }
            await pause()
        }
        /// Clicks a point of a view, given as fractions of its size.
        func click(_ view: NSView, _ x: Double, _ y: Double) async {
            await comeForward(window)
            let at = view.convert(NSPoint(x: view.bounds.width * x, y: view.bounds.height * y), to: nil)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                if let event = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                                  windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                                                  clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0) {
                    NSApp.postEvent(event, atStart: false)
                }
            }
            await pause()
        }
        func says(_ text: String) -> Bool {
            panel.root?.all.contains { if case .text(let t, _) = $0.content { t == text } else { false } } ?? false
        }

        snapshot("6-sheet.png")
        guard let number = all(NSTextField.self, in: content).first(where: { $0.stringValue == "1" }) else {
            print("FAIL  no number field"); return failures + 1
        }
        window.makeFirstResponder(number)
        await pause()
        await key("1"); await key(".")
        expect(number.currentEditor()?.string == "1.", "a number field keeps a trailing dot (\(number.currentEditor()?.string ?? "?"))")
        await key("5")
        expect(says("Level is 1.5"), "and reaches 1.5")
        number.currentEditor()?.selectAll(nil)
        await key("-")
        expect(number.currentEditor()?.string == "-", "a lone minus stays while typing (\(number.currentEditor()?.string ?? "?"))")
        await key("3")
        expect(says("Level is -3"), "and reaches -3")
        await key("a")
        expect(number.currentEditor()?.string == "-3", "letters can't be typed (\(number.currentEditor()?.string ?? "?"))")
        number.currentEditor()?.selectAll(nil)
        await key("\u{7F}", code: 51)
        window.makeFirstResponder(nil)
        await pause()
        expect(says("No level"), "leaving it empty says there's no number")

        /// Clicks at a point from the window's top-left.
        func click(atX x: Double, y: Double) async {
            await click(content, x / content.bounds.width, (y - (window.frame.height - content.bounds.height)) / content.bounds.height)
        }
        await click(atX: 261, y: 199)  // the fourth pip
        expect(panel.root?.all.contains { if case .drawing(let d) = $0.content { d.label == "Luck: 4 of 5" } else { false } } == true,
               "clicking a pip, drawn by the script, sets it")
        await click(atX: 21, y: 228)  // the checkbox
        expect(says("Lose 1 Life each turn."), "clicking the checkbox reaches the script")
        snapshot("7-sheet-used.png")

        if let tabs = all(NSSegmentedControl.self, in: content).first {
            await click(tabs, 0.75, 0.5)
            expect(says("0 characters"), "clicking a tab shows it")
        } else {
            expect(false, "found the tabs")
        }
        if let area = all(NSTextView.self, in: content).first(where: { !$0.isFieldEditor }) {
            window.makeFirstResponder(area)
            await pause()
            await key("a"); await key("b"); await key("\u{F702}", code: 123); await key("x")
            expect(area.string == "axb" && says("3 characters"), "typing mid-text in a text area (\(area.string))")
            let before = panel.revision
            Model.shared.script.refresh()
            await pause()
            expect(panel.revision == before + 1 && area.selectedRange().location == 2, "a redraw leaves its cursor (at \(area.selectedRange().location))")
        } else {
            expect(false, "found the text area")
        }
        snapshot("8-notes.png")
        window.close()
        return failures
    }
}
