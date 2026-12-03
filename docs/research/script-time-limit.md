# Apple's unpublished script time limit

`JSContextGroupSetExecutionTimeLimit`, researched 2026-12-02: WebKit's source, and the probes beside this file run on
macOS 27.2.1 (build 26B131) with `swiftc -O`. The probes load it with `dlsym`. Nothing here is a promise from Apple.

## What it is

Declared in WebKit's private header, not in the SDK's public ones; the symbol is exported by the system framework.

    void JSContextGroupSetExecutionTimeLimit(JSContextGroupRef, double seconds, JSShouldTerminateCallback, void *context);
    void JSContextGroupClearExecutionTimeLimit(JSContextGroupRef);

The header marks it available since macOS 10.6; its mechanism was reworked as recently as January 2025 (commit
"Use VMTraps' WorkQueue for Watchdog"), and WebKit has tests for it.

The callback returns true to stop the script, false to give it another period. The limit covers a context group.
WebKit tests it under its interpreter and compilers.

## Measured (limit 0.5s, or 0.2s for the later probes)

| Runaway | Result |
|---|---|
| Empty loop, hot loop calling a function, endless recursion | Stopped on time |
| Loop that catches errors | Stopped; `catch` can't intercept it |
| `try … finally` | Stopped; `finally` does not run |
| Large array built with `map`, then sorted | Stopped on time, likely while still in script code |
| One long built-in with no script in it (sorting 30 million numbers, about 1.3s; limit 0.1s) | **Not stopped**: it finished, with no exception |
| Loop that keeps allocating | Stopped on time at 0.5s. It sets no memory limit; longer limits weren't tried |
| Two backtracking regular expressions | Ran about 1s even with a shorter limit; without a limit they end by themselves at the same point |
| `/a*a*b/` against 200,000 letters, limit 0.5s | **Not stopped**: still running after 60s, killed |
| Endless promise chain | Stopped, but see below |
| Host function that sleeps 1.5s | Not stopped: waiting doesn't count, only CPU time |

The context kept working afterwards, and the limit stayed in force. The same results under the hardened runtime
without the JIT entitlement.

## Running the probes

In `time-limit-probes/`: build each `.swift` file with `swiftc -O`. `python3 run.py ./limit` runs every case of
`limit.swift`, each with a time cap; `more` takes no argument; `third` takes `scan` or `sort`.

## The trap: endless promise chains

The chain is stopped, but a plain `evaluateScript` reports **no exception** and its result can't be read as a string.
The **next** evaluation is spoiled: it reports "JavaScript execution terminated", with or without a value. Through
`JSValue.call`, the call reports it and so does the next one.

What works, and Mullion does (`Sources/Mullion/TimeLimit.swift`, with tests): record in the callback that it fired,
treat that run as failed whatever the exception says, then run an empty script to take what's left over.

Guildhall has this bug today (checked through `ScriptSession`): such a script reports success, the map change it made
before is kept, and the next, innocent script fails with "JavaScript execution terminated."

Mullion's tests also show that the limit starts afresh for each run, and that time the app's own function spends
computing counts: the script is stopped once it gets control back. Waiting (sleeping) doesn't count.

## Regular expressions

WebKit bug 331378 (https://bugs.webkit.org/show_bug.cgi?id=331378, filed 2026-11-12, open) says regular expression
backtracking doesn't check the limit. Our probes agree: some patterns hit a cap of the engine's own after about a
second, but `/a*a*b/` ran far past it. We found no upper bound.

## Not checked

- Whether other apps rely on the function, or anything Apple has said about it.
- Whether Guildhall's Modules' Actions and Hooks hit the promise chain bug; only the console's session was tried.
- Memory use under longer limits.

## Sources

- https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/JSContextRefPrivate.h
- https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/runtime/Watchdog.cpp
- https://github.com/WebKit/WebKit/blob/main/Source/JavaScriptCore/API/tests/ExecutionTimeLimitTest.cpp
