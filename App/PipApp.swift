//
//  PipApp.swift
//  Pip
//
//  No Dock icon and no main window: Pip lives in the notch (or a floating
//  pill on screens without one), with a minimal menu-bar item as fallback.
//

import SwiftUI
import Sparkle

@main
struct PipApp: App {
    @NSApplicationDelegateAdaptor(CompanionAppDelegate.self) var appDelegate

    var body: some Scene {
        // The app lives entirely in the menu bar panel managed by the AppDelegate.
        // This empty Settings scene satisfies SwiftUI's requirement for at least
        // one scene but is never shown (LSUIElement=true removes the app menu).
        Settings {
            EmptyView()
        }
        .commands {
            // ⌘, opens Pip's own Settings window instead of this empty scene.
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") {
                    SettingsWindowController.shared.show()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

/// Manages the companion lifecycle: creates the notch home and starts
/// the companion voice pipeline on launch.
@MainActor
final class CompanionAppDelegate: NSObject, NSApplicationDelegate {
    private var notchController: NotchController?
    private var statusItemController: StatusItemController?
    #if DEBUG
    private var debugUIHooks: DebugUIHooks?
    #endif
    private let companionManager = CompanionManager()
    private var sparkleUpdaterController: SPUStandardUpdaterController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("🎯 Pip: Starting...")
        print("🎯 Pip: Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown")")

        UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 0])

        // When the app is only the host for unit tests, don't start the menu bar
        // panel, permission checks or the global shortcut.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return
        }

        let notch = NotchController(companionManager: companionManager)
        notchController = notch
        statusItemController = StatusItemController(notchController: notch, companionManager: companionManager)
        #if DEBUG
        debugUIHooks = DebugUIHooks(notch: notch, companionManager: companionManager)
        #endif
        SettingsWindowController.shared.companionManager = companionManager
        companionManager.start()
        // Auto-open the panel if the user still needs to do something:
        // either they haven't onboarded yet, or permissions were revoked.
        if !companionManager.hasCompletedOnboarding || !companionManager.allPermissionsGranted {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { notch.open(byHover: false) }
        }
        // Sparkle stays off until signed releases (plan §6.5B, M5.10).
        // startSparkleUpdater()
    }

    func applicationWillTerminate(_ notification: Notification) {
        companionManager.stop()
    }

    private func startSparkleUpdater() {
        let updaterController = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        self.sparkleUpdaterController = updaterController

        do {
            try updaterController.updater.start()
        } catch {
            print("⚠️ Pip: Sparkle updater failed to start: \(error)")
        }
    }
}
