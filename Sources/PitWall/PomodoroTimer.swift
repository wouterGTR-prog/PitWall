import Foundation
import AppKit
import UserNotifications
import Combine

final class PomodoroTimer: ObservableObject {
    enum Phase: String {
        case idle = "Klaar om te starten"
        case work = "Focus"
        case shortBreak = "Pauze"
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var remainingSeconds: Int = 25 * 60
    @Published var workMinutes: Int = 25
    @Published var breakMinutes: Int = 5
    @Published private(set) var completedPomodoros = 0

    var isRunning: Bool { timer != nil }

    /// Wordt door de app gezet zodat de menu bar titel mee-tikt.
    var onTick: ((String?) -> Void)?

    private var timer: Timer?

    var timeString: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    func start() {
        if phase == .idle {
            phase = .work
            remainingSeconds = workMinutes * 60
        }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        publishTitle()
    }

    func pause() {
        timer?.invalidate()
        timer = nil
        publishTitle()
    }

    func reset() {
        timer?.invalidate()
        timer = nil
        phase = .idle
        remainingSeconds = workMinutes * 60
        onTick?(nil)
    }

    private func tick() {
        guard remainingSeconds > 0 else {
            advancePhase()
            return
        }
        remainingSeconds -= 1
        publishTitle()
    }

    private func advancePhase() {
        switch phase {
        case .work:
            completedPomodoros += 1
            phase = .shortBreak
            remainingSeconds = breakMinutes * 60
            notify(title: "Pomodoro klaar! 🍅", body: "Tijd voor \(breakMinutes) minuten pauze.")
        case .shortBreak, .idle:
            phase = .work
            remainingSeconds = workMinutes * 60
            notify(title: "Pauze voorbij", body: "Volgende focusblok van \(workMinutes) minuten.")
        }
        publishTitle()
    }

    private func publishTitle() {
        if isRunning {
            let symbol = phase == .work ? "🍅" : "☕️"
            onTick?("\(symbol) \(timeString)")
        } else {
            onTick?(nil)
        }
    }

    private func notify(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
