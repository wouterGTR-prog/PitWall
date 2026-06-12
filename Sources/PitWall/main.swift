import AppKit

// PitWall — menu bar app voor per-app audio routing (L/R), auto-mute en pomodoro.
// Vereist macOS 14.4 of nieuwer (Core Audio process taps).

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory) // geen dock icon
app.run()
