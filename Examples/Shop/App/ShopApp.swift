import AppKit
import Mullion
import MullionUI
import ShopCore
import SwiftUI

@MainActor
final class Model {
    static let shared = Model()
    let shop = Shop()
    let script: Script
    let panel: Panel

    private init() {
        do {
            script = try shop.script()
            panel = try script.open("shop")
        } catch {
            fatalError("\(error)")
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run from the command line, the app would otherwise leave the keyboard with the terminal.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let folder = ProcessInfo.processInfo.environment["MULLION_CHECK"] { SelfCheck.run(into: folder) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct ShopApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("Shop", id: "shop") {
            VStack(spacing: 0) {
                PanelView(panel: Model.shared.panel)
                    .frame(width: 308, height: 480)
                Divider()
                // The app's own controls, outside the script's panel.
                HStack {
                    Button("Undo Purchase") { Model.shared.shop.undo() }
                    Button("Redo Purchase") { Model.shared.shop.redo() }
                }
                .padding(10)
            }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(after: .undoRedo) {
                Button("Undo Purchase") { Model.shared.shop.undo() }.keyboardShortcut("z", modifiers: [.command, .option])
                Button("Redo Purchase") { Model.shared.shop.redo() }.keyboardShortcut("z", modifiers: [.command, .option, .shift])
            }
        }
    }
}
