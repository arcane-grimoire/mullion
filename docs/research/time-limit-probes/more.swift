import Foundation
import JavaScriptCore
typealias Should = @convention(c) (JSContextRef?, UnsafeMutableRawPointer?) -> Bool
typealias Set_ = @convention(c) (JSContextGroupRef?, Double, Should?, UnsafeMutableRawPointer?) -> Void
let set = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "JSContextGroupSetExecutionTimeLimit")!, to: Set_.self)
nonisolated(unsafe) var fired = 0
setvbuf(stdout, nil, _IONBF, 0)
func make() -> JSContext { let c = JSContext()!; set(JSContextGetGroup(c.jsGlobalContextRef), 0.2, { _, _ in fired += 1; return true }, nil); return c }
func text(_ v: JSValue?) -> String { guard let v else { return "nil" }; let s: String? = v.toString(); return s.map { String($0.prefix(30)) } ?? "(unreadable)" }
func run(_ c: JSContext, _ s: String) -> String {
    fired = 0; let t = Date(); let r = c.evaluateScript(s); let e = c.exception?.toString(); c.exception = nil
    return String(format: "%.2fs fired=%d ", Date().timeIntervalSince(t), fired) + "result=\(text(r)) exception=\(e.map { String($0.prefix(40)) } ?? "none")"
}
print("-- endless promise chain")
let c = make()
print(" first  ", run(c, "var done = 'before'; function again(){ Promise.resolve().then(again) } again(); done = 'returned'; done"))
for i in 1...3 { print(" next \(i) ", run(c, "done + ' ' + (40+\(i))")) }
print(" promise still works", run(c, "var p='no'; Promise.resolve().then(()=>p='yes'); 1"), run(c, "p"))
print("-- same, called as a function (the way Mullion calls scripts)")
let d = make()
d.evaluateScript("function h(){ Promise.resolve().then(function again(){ Promise.resolve().then(again) }); return 'ok' }")
fired = 0; let t = Date(); let r = d.objectForKeyedSubscript("h").call(withArguments: [])
print(" call", String(format: "%.2fs", Date().timeIntervalSince(t)), "fired=\(fired)", "result=\(text(r))", "exception=\(d.exception.map { text($0) } ?? "none")")
print(" next", run(d, "40+2"), "| again", run(d, "40+2"))
print("-- regular expressions (limit 0.2s)")
for n in [24, 28, 34, 60, 2000] {
    print(" nested  n=\(n)", run(make(), "/(.|.+?|\\d*)*x/.test('x' + 'a'.repeat(\(n)))"))
}
print(" many regex calls in one statement", run(make(), "var s='x'+'a'.repeat(60); Array.from({length:200}, ()=>/(.|.+?|\\d*)*x/.test(s)).length"))
