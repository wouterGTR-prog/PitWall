import Foundation
import CoreAudio
import AVFoundation
import AppKit
import Combine

/// Centrale manager: vindt apps die audio spelen, beheert de mix-engine,
/// en regelt auto-mute bij device disconnect / sleep / lock (à la yonilevy/automute).
final class AudioManager: ObservableObject {
    @Published private(set) var channels: [AudioChannel] = []
    @Published var autoMuteEnabled = true
    @Published private(set) var statusMessage: String?

    /// Snelle aan/uit-knop: zet alle routing uit (audio loopt weer normaal via
    /// macOS) zonder de app te quiten. Actieve kanalen worden onthouden en
    /// hersteld zodra je 'm weer aanzet.
    @Published var masterEnabled = true {
        didSet {
            guard masterEnabled != oldValue else { return }
            masterEnabled ? restoreSuspendedChannels() : suspendAllChannels()
        }
    }
    private var suspendedChannelIDs: [String] = []

    private let engine = AVAudioEngine()
    private var engineStarted = false
    private var refreshTimer: Timer?
    private var lastOutputDeviceID: AudioObjectID = .unknown
    private var ownPID = ProcessInfo.processInfo.processIdentifier

    init() {
        startEngineConfigChangeListener()
        refreshProcesses()
        startProcessListListener()
        startDefaultDeviceListener()
        startSleepAndLockListeners()
        // Fallback polling: process-lijst elke 3 sec verversen
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.refreshProcesses()
            self?.refreshNowPlaying()
        }
    }

    // MARK: - Engine

    /// Als macOS de audio-configuratie wijzigt (device wisselt, mute/volume op
    /// apparaatniveau, sample rate verandert) stopt AVAudioEngine zichzelf.
    /// Zonder nette afhandeling kan een volgende engine-aanroep de app laten
    /// crashen. Hier breken we alles gecontroleerd af en bouwen het opnieuw op.
    private func startEngineConfigChangeListener() {
        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            self?.handleEngineConfigChange()
        }
    }

    private func handleEngineConfigChange() {
        let activeIDs = channels.filter { $0.isActive }.map(\.id)
        for channel in channels where channel.isActive {
            channel.deactivate(engine: engine)
        }
        engine.stop()
        engineStarted = false
        objectWillChange.send()

        guard masterEnabled, !activeIDs.isEmpty else { return }
        // Even wachten tot het nieuwe device gesetteld is, dan herstellen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, self.masterEnabled else { return }
            self.ensureEngineRunning()
            for channel in self.channels where activeIDs.contains(channel.id) {
                channel.activate(engine: self.engine)
            }
            self.objectWillChange.send()
        }
    }

    private func ensureEngineRunning() {
        guard !engineStarted else { return }
        do {
            // mainMixer expliciet aan output koppelen
            engine.connect(engine.mainMixerNode, to: engine.outputNode, format: nil)
            try engine.start()
            engineStarted = true
        } catch {
            statusMessage = "Audio engine kon niet starten: \(error.localizedDescription)"
        }
    }

    private func stopEngineIfIdle() {
        if channels.allSatisfy({ !$0.isActive }) && engineStarted {
            engine.stop()
            engineStarted = false
        }
    }

    // MARK: - Kanaal aan/uit

    func refreshNowPlaying() {
        for channel in channels where channel.supportsTrackInfo {
            channel.refreshNowPlaying()
        }
    }

    func toggleChannel(_ channel: AudioChannel) {
        guard masterEnabled else { return }
        if channel.isActive {
            channel.deactivate(engine: engine)
            stopEngineIfIdle()
        } else {
            ensureEngineRunning()
            channel.activate(engine: engine)
        }
        objectWillChange.send()
    }

    private func suspendAllChannels() {
        suspendedChannelIDs = channels.filter { $0.isActive }.map(\.id)
        for channel in channels where channel.isActive {
            channel.deactivate(engine: engine)
        }
        stopEngineIfIdle()
        objectWillChange.send()
    }

    private func restoreSuspendedChannels() {
        guard !suspendedChannelIDs.isEmpty else { return }
        ensureEngineRunning()
        for channel in channels where suspendedChannelIDs.contains(channel.id) {
            channel.activate(engine: engine)
        }
        suspendedChannelIDs = []
        objectWillChange.send()
    }

    func muteAll(reason: String) {
        for channel in channels where channel.isActive {
            channel.pauseSource()
            channel.isMuted = true
        }
        if engineStarted { engine.pause() }
        statusMessage = reason
        objectWillChange.send()
    }

    func unmuteAll() {
        if engineStarted {
            try? engine.start()
        }
        for channel in channels where channel.isActive {
            channel.isMuted = false
        }
        statusMessage = nil
        objectWillChange.send()
    }

    // MARK: - Process discovery

    /// Vindt alle processen die op dit moment audio uitsturen en groepeert
    /// ze per app (zodat bijv. alle Chrome helper-processen één kanaal vormen).
    func refreshProcesses() {
        let processObjects = AudioObjectID.system.readObjectList(kAudioHardwarePropertyProcessObjectList)

        struct Found { var pids: [pid_t] = []; var name: String; var icon: NSImage? }
        var grouped: [String: Found] = [:]

        for object in processObjects {
            let isRunningOutput: UInt32 = object.read(kAudioProcessPropertyIsRunningOutput, defaultValue: 0)
            guard isRunningOutput != 0 else { continue }

            let pid: pid_t = object.read(kAudioProcessPropertyPID, defaultValue: pid_t(-1))
            guard pid > 0, pid != ownPID else { continue }

            let rawBundleID = object.readString(kAudioProcessPropertyBundleID) ?? "pid.\(pid)"

            // Systeemprocessen overslaan — o.a. het feedback-bliepje van de
            // volumetoetsen (F10/F11) komt uit zo'n daemon en hoort niet in de lijst.
            let loweredRaw = rawBundleID.lowercased()
            if Self.ignoredBundlePrefixes.contains(where: { loweredRaw.hasPrefix($0) }) { continue }

            let resolved = Self.resolveApp(bundleID: rawBundleID, pid: pid)

            if grouped[resolved.canonicalID] == nil {
                grouped[resolved.canonicalID] = Found(name: resolved.name, icon: resolved.icon)
            }
            grouped[resolved.canonicalID]?.pids.append(pid)
        }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            var newChannels: [AudioChannel] = []
            for (bundleID, info) in grouped.sorted(by: { $0.value.name < $1.value.name }) {
                if let existing = self.channels.first(where: { $0.id == bundleID }) {
                    newChannels.append(existing)
                } else {
                    newChannels.append(AudioChannel(
                        id: bundleID,
                        displayName: info.name,
                        icon: info.icon,
                        pids: info.pids
                    ))
                }
            }
            // Actieve kanalen behouden, ook als de app heel even geen audio speelt
            for channel in self.channels where channel.isActive && !newChannels.contains(where: { $0.id == channel.id }) {
                newChannels.append(channel)
            }
            if newChannels.map(\.id) != self.channels.map(\.id) {
                self.channels = newChannels
            }
        }
    }

    /// "com.google.Chrome.helper" → "com.google.Chrome", etc.
    static func normalizeBundleID(_ bundleID: String) -> String {
        let lowered = bundleID.lowercased()
        if let range = lowered.range(of: ".helper") {
            return String(bundleID[..<range.lowerBound])
        }
        return bundleID
    }

    /// Bekende proces-families → nette appnaam + canoniek bundle ID.
    /// Safari speelt audio via aparte WebKit-processen; zonder deze mapping
    /// zou er "GPU Process" of "com.apple.WebKit.GPU" in de lijst staan.
    private static let friendlyOverrides: [(prefix: String, canonicalID: String, name: String)] = [
        ("com.apple.webkit", "com.apple.Safari", "Safari"),
        ("com.apple.safari", "com.apple.Safari", "Safari"),
        ("com.google.chrome", "com.google.Chrome", "Google Chrome"),
        ("org.mozilla", "org.mozilla.firefox", "Firefox"),
        ("com.microsoft.edgemac", "com.microsoft.edgemac", "Microsoft Edge"),
        ("com.brave.browser", "com.brave.Browser", "Brave"),
        ("com.operasoftware", "com.operasoftware.Opera", "Opera"),
        ("com.vivaldi", "com.vivaldi.Vivaldi", "Vivaldi"),
        ("com.microsoft.teams", "com.microsoft.teams2", "Microsoft Teams"),
        ("us.zoom", "us.zoom.xos", "Zoom"),
        ("com.tinyspeck.slackmacgap", "com.tinyspeck.slackmacgap", "Slack"),
        ("com.hnc.discord", "com.hnc.Discord", "Discord"),
        ("com.spotify", "com.spotify.client", "Spotify")
    ]

    /// Audio-daemons van macOS zelf die we nooit als kanaal willen tonen.
    static let ignoredBundlePrefixes: [String] = [
        "com.apple.audio.",
        "com.apple.coreaudio",
        "com.apple.systemsound",
        "com.apple.controlcenter",
        "com.apple.notificationcenter",
        "com.apple.accessibility",
        "com.apple.universalaccess",
        "com.apple.voiceover",
        "com.apple.speech",
        "com.apple.siri",
        "com.apple.donotdisturbd"
    ]

    struct ResolvedApp {
        let canonicalID: String
        let name: String
        let icon: NSImage?
    }

    static func resolveApp(bundleID: String, pid: pid_t) -> ResolvedApp {
        let normalized = normalizeBundleID(bundleID)
        let lowered = normalized.lowercased()

        // 1. Bekende families (Safari/WebKit, browsers, Teams, ...)
        for override in friendlyOverrides where lowered.hasPrefix(override.prefix) {
            return ResolvedApp(
                canonicalID: override.canonicalID,
                name: override.name,
                icon: appIcon(forBundleID: override.canonicalID)
            )
        }

        // 2. Geïnstalleerde app opzoeken op bundle ID → nette naam + icoon
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: normalized) {
            var name = FileManager.default.displayName(atPath: url.path)
            if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
            return ResolvedApp(
                canonicalID: normalized,
                name: name,
                icon: NSWorkspace.shared.icon(forFile: url.path)
            )
        }

        // 3. Fallback: het draaiende proces zelf
        let running = NSRunningApplication(processIdentifier: pid)
        return ResolvedApp(
            canonicalID: normalized,
            name: running?.localizedName ?? normalized,
            icon: running?.icon
        )
    }

    static func appIcon(forBundleID bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }

    // MARK: - Listeners (auto-mute triggers, gebaseerd op automute)

    private func startProcessListListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(.system, &address, .main) { [weak self] _, _ in
            self?.refreshProcesses()
        }
    }

    private func startDefaultDeviceListener() {
        lastOutputDeviceID = AudioObjectID.system.read(
            kAudioHardwarePropertyDefaultOutputDevice,
            defaultValue: AudioObjectID.unknown
        )
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectAddPropertyListenerBlock(.system, &address, .main) { [weak self] _, _ in
            guard let self else { return }
            let newDevice = AudioObjectID.system.read(
                kAudioHardwarePropertyDefaultOutputDevice,
                defaultValue: AudioObjectID.unknown
            )
            defer { self.lastOutputDeviceID = newDevice }
            guard self.autoMuteEnabled, newDevice != self.lastOutputDeviceID else { return }
            // Output device gewisseld — bij AirPods die uitvallen schakelt macOS
            // terug naar de interne speakers. Dan alles pauzeren/muten.
            self.muteAll(reason: "Audio-apparaat gewisseld — alles gepauzeerd")
        }
    }

    private func startSleepAndLockListeners() {
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.autoMuteEnabled else { return }
            self.muteAll(reason: "Mac gaat slapen — alles gepauzeerd")
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.apple.screenIsLocked"),
            object: nil, queue: .main
        ) { [weak self] _ in
            guard let self, self.autoMuteEnabled else { return }
            self.muteAll(reason: "Scherm vergrendeld — alles gepauzeerd")
        }
    }
}
