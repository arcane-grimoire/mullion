import Foundation
import JavaScriptCore
typealias Should = @convention(c) (JSContextRef?, UnsafeMutableRawPointer?) -> Bool
typealias Set_ = @convention(c) (JSContextGroupRef?, Double, Should?, UnsafeMutableRawPointer?) -> Void
setvbuf(stdout, nil, _IONBF, 0)
let set = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "JSContextGroupSetExecutionTimeLimit")!, to: Set_.self)
func run(_ label: String, limit: Double?, _ setup: String, _ script: String) {
    let c = JSContext()!
    c.evaluateScript(setup)
    if let limit { set(JSContextGetGroup(c.jsGlobalContextRef), limit, { _, _ in true }, nil) }
    let t = Date(); c.evaluateScript(script)
    let e: String? = c.exception.flatMap { $0.toString() }
    print(label, "limit=\(limit.map { "\($0)" } ?? "none")", String(format: "%.2fs", Date().timeIntervalSince(t)), "exception=\(e ?? "none")")
}
if CommandLine.arguments[1] == "scan" {
    run("regex scan   ", limit: 0.5, "var s = 'a'.repeat(200000)", "/a*a*b/.test(s)")
} else {
    for limit in [nil, 0.1] as [Double?] {
        run("one native sort", limit: limit, "var a = new Float64Array(3e7); for (var i = 0; i < a.length; i++) a[i] = (i * 7919) % 1000003", "a.sort(); 1")
    }
}
