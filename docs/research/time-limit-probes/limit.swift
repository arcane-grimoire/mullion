import Foundation
import JavaScriptCore

typealias Should = @convention(c) (JSContextRef?, UnsafeMutableRawPointer?) -> Bool
typealias Set_ = @convention(c) (JSContextGroupRef?, Double, Should?, UnsafeMutableRawPointer?) -> Void
let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "JSContextGroupSetExecutionTimeLimit")
guard let sym else { print("symbol missing"); exit(2) }
let set = unsafeBitCast(sym, to: Set_.self)

let ctx = JSContext()!
set(JSContextGetGroup(ctx.jsGlobalContextRef), 0.5, { _, _ in true }, nil)
let nap: @convention(block) () -> Void = { Thread.sleep(forTimeInterval: 1.5) }
ctx.setObject(nap, forKeyedSubscript: "nap" as NSString)

let cases: [String: String] = [
  "loop": "while (true) {}",
  "hotjit": "function f(i){return i+1}; var x=0; while (true) x=f(x)",
  "catch": "while (true) { try { while (true) {} } catch (e) {} }",
  "finally": "globalThis.ran='no'; try { while (true) {} } finally { globalThis.ran='yes'; while(true){} }",
  "recursion": "function r(){ try { r() } catch(e) {} ; r() } r()",
  "regex": "/(.|.+?|\\d*)*x/.test('x' + 'a'.repeat(40))",
  "regex2": "/^(a+)+$/.test('a'.repeat(34) + '!')",
  "native": "var a = new Array(3e7).fill(0).map((_, i) => (i * 7919) % 1000003); a.sort(); 'sorted'",
  "microtask": "function again(){ Promise.resolve().then(again) } again()",
  "blockedInHost": "nap(); var t=0; for (var i=0;i<1000;i++) t+=i; t",
  "memory": "var k=[]; while (true) k.push(new Array(1e5).fill(1.5))",
]
let name = CommandLine.arguments[1]
let start = Date()
let result = ctx.evaluateScript(cases[name]!)
let took = String(format: "%.2fs", Date().timeIntervalSince(start))
let ex = ctx.exception?.toString() ?? "none"
ctx.exception = nil
let after = ctx.evaluateScript("40 + 2")?.toString() ?? "nil"
let ran = ctx.evaluateScript("typeof ran === 'string' ? ran : '-'")?.toString() ?? "?"
// a second runaway in the same context must also stop
let s2 = Date(); ctx.evaluateScript("while (true) {}"); let again = String(format: "%.2fs", Date().timeIntervalSince(s2))
print("\(name): took \(took) exception=\(ex.prefix(60)) result=\(result?.isUndefined == false ? String(result!.toString().prefix(20)) : "-") after=\(after) finallyRan=\(ran) secondLoop=\(again)")
