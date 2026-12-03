import Foundation
import JavaScriptCore

/// Stops a script that runs too long, with a JavaScriptCore function Apple doesn't publish. It is looked up while
/// running: should it ever go, scripts still run, without a limit. What it can't stop is in
/// docs/research/script-time-limit.md.
final class TimeLimit {
    /// Set when the limit stops a script. JavaScriptCore doesn't always say so itself.
    private(set) var fired = false
    private(set) var applied = false

    private typealias ShouldTerminate = @convention(c) (JSContextRef?, UnsafeMutableRawPointer?) -> Bool
    private typealias SetLimit = @convention(c) (JSContextGroupRef?, Double, ShouldTerminate?, UnsafeMutableRawPointer?) -> Void

    /// The caller keeps this alive as long as the context.
    func apply(to context: JSContext, seconds: TimeInterval) {
        guard seconds > 0,
              let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "JSContextGroupSetExecutionTimeLimit") else { return }
        let set = unsafeBitCast(symbol, to: SetLimit.self)
        set(JSContextGetGroup(context.jsGlobalContextRef), seconds, { _, me in
            if let me { Unmanaged<TimeLimit>.fromOpaque(me).takeUnretainedValue().fired = true }
            return true
        }, Unmanaged.passUnretained(self).toOpaque())
        applied = true
    }

    /// Whether the limit stopped anything since this was last asked. If so, it first runs an empty script, which takes
    /// the error JavaScriptCore would otherwise hand to the next one.
    func stopped(_ context: JSContext) -> Bool {
        guard fired else { return false }
        context.evaluateScript("0")
        context.exception = nil
        fired = false
        return true
    }
}
