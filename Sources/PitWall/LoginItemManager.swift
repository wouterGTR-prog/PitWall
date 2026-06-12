import Foundation
import ServiceManagement
import Combine

/// "Start bij inloggen" via SMAppService (macOS 13+).
final class LoginItemManager: ObservableObject {
    @Published private(set) var startsAtLogin: Bool
    @Published var lastError: String?

    init() {
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }

    func toggle() {
        do {
            if startsAtLogin {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
            lastError = nil
        } catch {
            lastError = "Login item: \(error.localizedDescription)"
        }
        startsAtLogin = SMAppService.mainApp.status == .enabled
    }
}
