import Foundation
import JavaScriptCore
import Observation

/// A script running, with the functions the app offers it and the panels it has open. It has no files or network:
/// beyond the language itself, a script reaches only what the app offers.
@MainActor
public final class Script {
    public typealias Function = @MainActor ([Value]) throws -> Value

    private let context: JSContext
    private let runtime: JSValue
    private let limit = TimeLimit()
    /// How long one run of the script may compute: loading, opening, rendering or handling.
    public let timeLimit: TimeInterval
    /// False if this macOS no longer has what stops a script that runs too long.
    public var isTimeLimited: Bool { limit.applied }
    private var functions: [String: (changes: Bool, call: Function)] = [:]
    private var panels: [Weak] = []
    private var handling = false
    private var rendering = false
    private var changed = false
    private var thrown: String?

    private struct Weak { weak var panel: Panel? }

    public init(timeLimit: TimeInterval = 1) throws {
        guard let context = JSContext() else { throw MullionError("JavaScript is unavailable") }
        self.context = context
        self.timeLimit = timeLimit
        guard let url = Bundle.module.url(forResource: "prelude", withExtension: "js"),
              let runtime = context.evaluateScript(try String(contentsOf: url, encoding: .utf8), withSourceURL: url),
              context.exception == nil, runtime.isObject else {
            throw MullionError("Mullion's own script didn't load: \(context.exception?.toString() ?? "missing")")
        }
        self.runtime = runtime
        limit.apply(to: context, seconds: timeLimit)
    }

    /// Offers the script `host.name(…)`. Say it `changes` things if it does, so that rendering can't call it.
    public func offer(_ name: String, changes: Bool = false, _ call: @escaping Function) {
        functions[name] = (changes, call)
        let bridge: @convention(block) (String, String) -> JSValue? = { [weak self] name, arguments in
            let reply = MainActor.assumeIsolated { self?.call(name, arguments) } ?? .failure(MullionError("The script has gone"))
            let current = JSContext.current()
            switch reply {
            case .success(let json): return JSValue(object: json, in: current)
            case .failure(let error):
                current?.exception = JSValue(newErrorFromMessage: error.description, in: current)
                return nil
            }
        }
        runtime.invokeMethod("offer", withArguments: [name, JSValue(object: bridge, in: context) as Any])
    }

    private func call(_ name: String, _ arguments: String) -> Result<String, MullionError> {
        do {
            guard let function = functions[name] else { throw MullionError("There is no host.\(name)") }
            if rendering && function.changes {
                throw MullionError("host.\(name) changes things, so render can't call it; call it from a handler")
            }
            let values = try JSONDecoder().decode([Value].self, from: Data(arguments.utf8))
            return .success(try function.call(values).json)
        } catch {
            return .failure(error as? MullionError ?? MullionError("\(error)"))
        }
    }

    /// Runs the script's source, which registers its panels.
    public func load(_ source: String, name: String = "script.js") throws {
        context.exception = nil
        context.evaluateScript(source, withSourceURL: URL(string: name))
        try check()
    }

    public var panelNames: [String] {
        let json = runtime.invokeMethod("names", withArguments: [])?.toString() ?? "[]"
        return (try? JSONDecoder().decode([String].self, from: Data(json.utf8))) ?? []
    }

    /// Opens a panel, with fresh screen-only values.
    public func open(_ name: String) throws -> Panel {
        struct Opened: Decodable { var id: String; var title: String }
        let json = try invoke("open", [name]).toString() ?? ""
        let opened = try JSONDecoder().decode(Opened.self, from: Data(json.utf8))
        let panel = Panel(script: self, id: opened.id, title: opened.title)
        panels.removeAll { $0.panel == nil }
        panels.append(Weak(panel: panel))
        render(panel)
        return panel
    }

    /// The app calls this when values it holds have changed, such as after an undo. Every open panel redraws; during a
    /// handler, that waits until it returns.
    public func refresh() {
        if handling || rendering { changed = true; return }
        for panel in panels.compactMap(\.panel) { render(panel) }
    }

    func send(_ event: String, to piece: String, payload: Value?, from panel: Panel) {
        guard !handling, !rendering, !panel.closed else { return }
        handling = true
        changed = false
        var failure: String?
        var handled = true
        do {
            let argument: Any = try payload.map { try $0.json } ?? NSNull()
            handled = try invoke("event", [panel.id, piece, event, argument]).toBool()
        } catch {
            failure = "\(error)"
        }
        handling = false
        guard handled else { return }
        // One redraw, however many things the handler changed.
        if changed {
            changed = false
            refresh()
        } else {
            render(panel)
        }
        if let failure { panel.error = failure }
    }

    private func render(_ panel: Panel) {
        guard !panel.closed else { return }
        rendering = true
        defer { rendering = false; changed = false }
        do {
            let json = try invoke("render", [panel.id]).toString() ?? ""
            guard let root = try JSONDecoder().decode(RawNode.self, from: Data(json.utf8)).node() else {
                throw MullionError("render returned a kind of piece Mullion doesn't know")
            }
            panel.show(root)
        } catch {
            // The last good interface stays, with what went wrong.
            panel.error = "\(error)"
        }
    }

    func close(_ panel: Panel) {
        _ = try? invoke("close", [panel.id])
        panels.removeAll { $0.panel == nil || $0.panel === panel }
    }

    private func invoke(_ method: String, _ arguments: [Any]) throws -> JSValue {
        context.exception = nil
        let result = runtime.invokeMethod(method, withArguments: arguments)
        try check()
        guard let result else { throw MullionError("The script gave nothing back from \(method)") }
        return result
    }

    private func check() throws {
        if limit.stopped(context) {
            throw MullionError("The script ran too long and was stopped (the limit is \(timeLimit.formatted()) s)")
        }
        guard let exception = context.exception else { return }
        context.exception = nil
        let line = exception.objectForKeyedSubscript("line")
        let place = line.map { $0.isNumber ? " (line \($0.toInt32()))" : "" } ?? ""
        throw MullionError("\(exception.toString() ?? "Unknown error")\(place)")
    }
}

/// One open panel: what it shows now.
@MainActor @Observable
public final class Panel {
    public let id: String
    public let title: String
    public private(set) var root: Node?
    /// What went wrong the last time, if anything did.
    public internal(set) var error: String?
    /// Counts redraws.
    public private(set) var revision = 0
    public private(set) var closed = false
    @ObservationIgnored private let script: Script

    init(script: Script, id: String, title: String) {
        (self.script, self.id, self.title) = (script, id, title)
    }

    func show(_ root: Node) {
        self.root = root
        error = nil
        revision += 1
    }

    public func click(_ piece: String) { script.send("onClick", to: piece, payload: nil, from: self) }
    public func change(_ piece: String, to value: String) { script.send("onChange", to: piece, payload: .string(value), from: self) }
    public func change(_ piece: String, to value: Double?) {
        script.send("onChange", to: piece, payload: value.map(Value.number) ?? .null, from: self)
    }
    public func change(_ piece: String, to value: Bool) { script.send("onChange", to: piece, payload: .bool(value), from: self) }
    public func select(_ piece: String, tab: String) { script.send("onSelect", to: piece, payload: .string(tab), from: self) }
    public func submit(_ piece: String, value: String) { script.send("onSubmit", to: piece, payload: .string(value), from: self) }

    public func click(_ piece: String, atX x: Double, y: Double) {
        guard case .drawing(let drawing) = root?.all.first(where: { $0.id == piece })?.content else { return }
        let shape = drawing.shape(atX: x, y: y).map(Value.string) ?? .null
        script.send("onClick", to: piece, payload: .object(["x": .number(x), "y": .number(y), "shape": shape]), from: self)
    }

    /// Forgets the panel's screen-only values.
    public func close() {
        guard !closed else { return }
        closed = true
        script.close(self)
    }
}
