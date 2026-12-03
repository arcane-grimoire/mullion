import Foundation
import Testing
@testable import Mullion
import ShopCore

@MainActor
private func open(_ source: String) throws -> (Script, Panel) {
    let script = try Script()
    try script.load(source)
    return (script, try script.open("p"))
}

private func texts(_ panel: Node?) -> [String] {
    (panel?.all ?? []).compactMap { if case .text(let t, _) = $0.content { t } else { nil } }
}

@MainActor
private func button(_ title: String, _ panel: Panel) throws -> Node {
    try #require(panel.root?.all.first { if case .button(let t, _, _) = $0.content { t.hasPrefix(title) } else { false } })
}

@MainActor @Suite struct PanelTests {
    let counter = """
    mullion.panel("p", { title: "Counter", state: () => ({ n: 0 }),
      render: (s) => ui.column([ui.text(s.n), ui.button("Add", { onClick: () => { s.n++; s.n++; } })]) });
    """

    @Test func aHandlerRedrawsOnce() throws {
        let (_, panel) = try open(counter)
        #expect(panel.title == "Counter")
        #expect(panel.revision == 1)
        panel.click(try button("Add", panel).id)
        #expect(panel.revision == 2)
        #expect(texts(panel.root) == ["2"])
    }

    @Test func screenOnlyValuesAreForgottenOnClose() throws {
        let (script, panel) = try open(counter)
        panel.click(try button("Add", panel).id)
        panel.close()
        #expect(texts(try script.open("p").root) == ["0"])
    }

    @Test func aPieceThatComesAndGoesDoesNotRenameThoseAfterIt() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { state: () => ({ on: false }), render: (s) => ui.column([
          s.on && ui.text("extra"), ui.textField({ value: "" }), ui.button("Go", { onClick: () => { s.on = true; } })]) });
        """)
        func field() -> String? { panel.root?.all.first { if case .textField = $0.content { true } else { false } }?.id }
        let before = field()
        panel.click(try button("Go", panel).id)
        #expect(texts(panel.root) == ["extra"])
        #expect(field() == before)
    }

    @Test func keysFollowPiecesAndMayNotRepeat() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { state: () => ({ names: ["a", "b"] }), render: (s) => ui.column(
          s.names.map((n) => ui.button(n, { key: n, onClick: () => { s.names.reverse(); } }))) });
        """)
        let a = try button("a", panel).id
        panel.click(a)
        #expect(try button("a", panel).id == a)
        let (_, twice) = try open(#"mullion.panel("p", { render: () => ui.column([ui.text(1, { key: 1 }), ui.text(2, { key: 1 })]) });"#)
        #expect(twice.error?.contains("key") == true)
    }

    @Test func errorsAreShownAndTheLastGoodInterfaceStays() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { state: () => ({ bad: false }), render: (s) => {
          if (s.bad) throw new Error("broken");
          return ui.column([ui.button("Break", { onClick: () => { s.bad = true; } })]); } });
        """)
        panel.click(try button("Break", panel).id)
        #expect(panel.error?.contains("broken") == true)
        #expect(panel.root != nil)
        let script = try Script()
        #expect(throws: MullionError.self) { try script.load("nonsense(") }
        #expect(throws: MullionError.self) { try script.open("nobody") }
    }

    // The runaways here end by themselves after ten seconds, so that without a limit these tests fail rather than hang.
    nonisolated static let forever = "const end = Date.now() + 10000;"
    nonisolated static let loop = "{ \(forever) while (Date.now() < end) {} }"
    nonisolated static let chain = "{ \(forever) const again = () => { if (Date.now() < end) Promise.resolve().then(again); }; again(); }"

    @Test(arguments: [loop, chain, "{ \(forever) while (Date.now() < end) { try { while (Date.now() < end) {} } catch (e) {} } }"])
    func aRunawayHandlerIsStoppedAndTheNextOneIsNotBlamed(runaway: String) throws {
        let script = try Script(timeLimit: 0.2)
        try #require(script.isTimeLimited)
        try script.load("""
        mullion.panel("p", { state: () => ({ n: 0 }), render: (s) => ui.column([ui.text(s.n),
          ui.button("Run", { onClick: () => \(runaway) }), ui.button("Add", { onClick: () => { s.n++; } })]) });
        """)
        let panel = try script.open("p")
        for round in 1...2 {
            panel.click(try button("Run", panel).id)
            #expect(panel.error?.contains("was stopped") == true)
            panel.click(try button("Add", panel).id)
            #expect(panel.error == nil)
            #expect(texts(panel.root) == ["\(round)"])
        }
    }

    @Test(arguments: [loop, chain])
    func aRunawayIsStoppedWhileLoadingOpeningAndRendering(runaway: String) throws {
        let script = try Script(timeLimit: 0.2)
        try #require(script.isTimeLimited)
        #expect(throws: MullionError.self) { try script.load(runaway) }
        try script.load("""
        mullion.panel("opens", { state: () => { \(runaway); return {}; }, render: () => ui.text("x") });
        mullion.panel("renders", { render: () => { \(runaway); return ui.text("x"); } });
        mullion.panel("fine", { render: () => ui.text("fine") });
        """)
        #expect(throws: MullionError.self) { try script.open("opens") }
        let stuck = try script.open("renders")
        #expect(stuck.error?.contains("was stopped") == true)
        #expect(stuck.root == nil)
        let fine = try script.open("fine")
        #expect(fine.error == nil)
        #expect(texts(fine.root) == ["fine"])
    }

    private static func compute(_ seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {}
    }

    @Test func theLimitStartsAfreshForEachRun() throws {
        let script = try Script(timeLimit: 0.2)
        try #require(script.isTimeLimited)
        try script.load("""
        mullion.panel("p", { state: () => ({ n: 0 }), render: (s) => ui.column([ui.text(s.n),
          ui.button("Work", { onClick: () => { const end = Date.now() + 50; while (Date.now() < end) {} s.n++; } })]) });
        """)
        let panel = try script.open("p")
        for _ in 1...10 { panel.click(try button("Work", panel).id) }
        #expect(panel.error == nil)
        #expect(texts(panel.root) == ["10"])
    }

    @Test func timeTheAppComputesCountsAgainstTheScript() throws {
        let script = try Script(timeLimit: 0.2)
        try #require(script.isTimeLimited)
        var finished = false
        script.offer("work") { _ in Self.compute(0.5); finished = true; return .null }
        try script.load("""
        mullion.panel("p", { state: () => ({ n: 0 }), render: (s) => ui.column([ui.text(s.n),
          ui.button("Work", { onClick: () => { host.work(); for (let i = 0; i < 100000; i++) {} s.n++; } })]) });
        """)
        let panel = try script.open("p")
        panel.click(try button("Work", panel).id)
        #expect(finished)
        #expect(panel.error?.contains("was stopped") == true)
        #expect(texts(panel.root) == ["0"])
    }

    @Test func renderMayNotChangeThings() throws {
        let script = try Script()
        var calls = 0
        script.offer("wipe", changes: true) { _ in calls += 1; return .null }
        try script.load(#"mullion.panel("p", { render: () => { host.wipe(); return ui.text("x"); } });"#)
        let panel = try script.open("p")
        #expect(panel.error?.contains("render can't call it") == true)
        #expect(calls == 0)
    }

    @Test func unknownPiecesAreLeftOut() throws {
        let (_, panel) = try open(#"mullion.panel("p", { render: () => ui.column([{ type: "hologram" }, ui.text("hi")]) });"#)
        #expect(panel.root?.children.count == 1)
    }

    @Test func theTopmostClickableShapeIsHit() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { state: () => ({ hit: "-" }), render: (s) => ui.column([ui.text(s.hit),
          ui.drawing({ width: 100, height: 100, label: "d", onClick: (at) => { s.hit = String(at.shape); }, shapes: [
            ui.rect({ id: "under", x: 0, y: 0, width: 50, height: 50 }), ui.circle({ id: "over", x: 25, y: 25, radius: 10 }),
            ui.label({ x: 25, y: 25, text: "t" })] })]) });
        """)
        let drawing = try #require(panel.root?.children.last).id
        panel.click(drawing, atX: 25, y: 25)
        #expect(texts(panel.root) == ["over"])
        panel.click(drawing, atX: 2, y: 2)
        #expect(texts(panel.root) == ["under"])
        panel.click(drawing, atX: 90, y: 90)
        #expect(texts(panel.root) == ["null"])
    }

    @Test func formPiecesArriveWithTheirValues() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { render: () => ui.column([
          ui.grid([ui.text("a")], { columns: 40 }), ui.group("Box", [ui.text("b")]),
          ui.checkbox("Poisoned", { value: true }), ui.numberField({ value: 1.5 }), ui.numberField({ value: null }),
          ui.numberField({ value: NaN }), ui.textArea({ value: "two\\nlines" }),
          ui.tabs([ui.tab("one", "One", []), ui.text("not a tab"), ui.tab("two", "Two", [])], { selected: "gone" })]) });
        """)
        #expect(panel.error == nil)
        let c = try #require(panel.root?.children.map(\.content))
        guard case .grid(_, let columns) = c[0], case .group(let title, let box) = c[1], case .tabs(let tabs, let selected) = c[7]
        else { Issue.record("\(c)"); return }
        #expect(columns == 12)
        #expect(title == "Box" && box.children.count == 1)
        #expect(c[2] == .checkbox(label: "Poisoned", on: true))
        #expect(c[3] == .numberField(value: 1.5, placeholder: ""))
        #expect(c[4] == .numberField(value: nil, placeholder: ""))
        #expect(c[5] == .numberField(value: nil, placeholder: ""))
        #expect(c[6] == .textArea(value: "two\nlines"))
        #expect(tabs.children.count == 2 && selected == "one")
    }

    @Test func formPiecesTellTheScriptWhatChanged() throws {
        let (_, panel) = try open("""
        mullion.panel("p", { state: () => ({ got: [], tab: "a" }), render: (s) => ui.column([
          ui.text(JSON.stringify(s.got)),
          ui.checkbox("c", { value: false, onChange: (v) => { s.got.push(v); } }),
          ui.numberField({ value: 0, onChange: (v) => { s.got.push(v); } }),
          ui.textArea({ value: "", onChange: (v) => { s.got.push(v); } }),
          ui.tabs([ui.tab("a", "A", [ui.text("in a")]), ui.tab("b", "B", [ui.text("in b")])],
                  { selected: s.tab, onSelect: (n) => { s.tab = n; } })]) });
        """)
        let ids = try #require(panel.root?.children.map(\.id))
        panel.change(ids[1], to: true)
        panel.change(ids[2], to: -3.0)
        panel.change(ids[2], to: Double?.none)
        panel.change(ids[3], to: "hi")
        panel.select(ids[4], tab: "b")
        #expect(texts(panel.root).first == #"[true,-3,null,"hi"]"#)
        guard case .tabs(_, let selected) = panel.root?.children[4].content else { Issue.record("no tabs"); return }
        #expect(selected == "b")
    }

    @Test func numberTextIsComparedAsANumber() {
        #expect(NumberText.parse("1.") == 1 && NumberText.parse("1.50") == 1.5 && NumberText.parse("-3") == -3)
        for text in ["", "-", ".", "-."] { #expect(NumberText.isUnfinished(text), "\(text)") }
        for text in ["a", "1e5", "--1", "1.2.3", " 1", "inf"] { #expect(!NumberText.allows(text), "\(text)") }
        #expect(NumberText.format(3) == "3" && NumberText.format(-1.5) == "-1.5" && NumberText.format(nil) == "")
    }

    @Test(arguments: [0.00001, -0.000000125, 1e15, 1e22, -2.5e30, 0.1, 123456.789, 0])
    func everyNumberCanBeShownInAField(number: Double) {
        let text = NumberText.format(number)
        #expect(NumberText.allows(text), "\(text)")
        #expect(NumberText.parse(text) == number, "\(text)")
    }

    @Test func theSheetBuildsCountersAndPipsFromSmallerPieces() throws {
        let panel = try Shop().script().open("sheet")
        #expect(panel.error == nil)
        func plus() throws -> Node { try button("+", panel) }
        panel.click(try plus().id)
        #expect(texts(panel.root).contains("7/9"))
        func luck() -> (id: String, label: String)? {
            panel.root?.all.lazy.compactMap { n in if case .drawing(let d) = n.content { (n.id, d.label) } else { nil } }.first
        }
        let drawing = try #require(luck()).id
        panel.click(drawing, atX: 11 + 3 * 22, y: 10)
        #expect(luck()?.label == "Luck: 4 of 5")
        panel.click(drawing, atX: 11 + 3 * 22, y: 10)
        #expect(luck()?.label == "Luck: 3 of 5")
    }

    @Test func coloursAreRolesOrHex() {
        #expect(Paint("accent") == .role(.accent))
        #expect(Paint("#ff000080") == .rgba(red: 1, green: 0, blue: 0, alpha: 128.0 / 255))
        #expect(Paint("#+12345") == nil)
        #expect(Paint("chartreuse") == nil)
    }

    @Test func buyingIsSavedByTheAppAndUndone() throws {
        let shop = Shop()
        let script = try shop.script()
        let panel = try script.open("shop")
        #expect(panel.error == nil)
        panel.click(try button("Add", panel).id)
        #expect(texts(panel.root).contains("Basket: Sword"))
        #expect(shop.gold == 50)
        let before = panel.revision
        panel.click(try button("Buy", panel).id)
        #expect(panel.revision == before + 1)
        #expect(shop.gold == 40 && shop.owned == ["sword"])
        #expect(texts(panel.root).contains("40 gold"))
        shop.undo()
        #expect(shop.gold == 50 && shop.owned.isEmpty)
        #expect(texts(panel.root).contains("50 gold"))
        #expect(texts(panel.root).contains("Basket is empty"))
        shop.redo()
        #expect(texts(panel.root).contains("40 gold"))
    }

    @Test func aRefusedPurchaseSaysWhy() throws {
        let shop = Shop()
        let script = try shop.script()
        try script.load(#"mullion.panel("p", { render: () => ui.button("Greedy", { onClick: () => host.buy(["bow","bow","bow","bow"]) }) });"#)
        let panel = try script.open("p")
        panel.click(try button("Greedy", panel).id)
        #expect(panel.error?.contains("60 gold") == true)
        #expect(shop.gold == 50 && !shop.undoManager.canUndo)
    }

    @Test func everythingAScriptIsGivenIsDeclared() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/Mullion/Resources/mullion.d.ts")
        let types = try String(contentsOf: url, encoding: .utf8)
        let (_, panel) = try open(#"mullion.panel("p", { render: () => ui.text(Object.keys(ui).concat(Object.keys(mullion)).join(",")) });"#)
        for name in try #require(texts(panel.root).first).split(separator: ",") {
            #expect(types.contains("  \(name)(") || types.contains("  \(name)<"), "\(name) isn't declared")
        }
    }
}
