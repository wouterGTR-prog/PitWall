import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let audioManager = AudioManager()
    private let pomodoro = PomodoroTimer()
    private let todoStore = TodoStore()
    private let loginItem = LoginItemManager()
    private let playlistStore = PlaylistStore()
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        PomodoroTimer.requestNotificationPermission()

        if !UserDefaults.standard.bool(forKey: "hasSeenOnboarding") {
            showOnboarding()
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "flag.checkered",
                accessibilityDescription: "PitWall"
            )
            button.action = #selector(togglePopover)
            button.target = self
        }

        // Pomodoro tikt mee in de menu bar
        pomodoro.onTick = { [weak self] title in
            guard let button = self?.statusItem.button else { return }
            button.title = title.map { " \($0)" } ?? ""
        }

        let contentView = ContentView(
            audioManager: audioManager,
            pomodoro: pomodoro,
            todoStore: todoStore,
            loginItem: loginItem,
            playlistStore: playlistStore,
            onShowHelp: { [weak self] in self?.showOnboarding() }
        )
        popover = NSPopover()
        popover.contentSize = NSSize(width: 400, height: 620)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: contentView)
    }

    func showOnboarding() {
        UserDefaults.standard.set(true, forKey: "hasSeenOnboarding")
        if let window = onboardingWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let view = OnboardingView { [weak self] in
            self?.onboardingWindow?.close()
        }
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "Welkom bij PitWall"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        onboardingWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            audioManager.refreshProcesses()
            audioManager.refreshNowPlaying()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
