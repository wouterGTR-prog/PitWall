import Foundation
import AVFoundation
import AppKit

/// Track-informatie voor scriptbare media-apps (Spotify, Music, ...).
struct NowPlaying: Equatable {
    var track: String?
    var artist: String?
    var artworkURL: URL?
    var isPlaying: Bool
}

/// Eén "kanaal" in de mixer = één app (mogelijk meerdere processen, bijv. Chrome helpers).
final class AudioChannel: ObservableObject, Identifiable {
    let id: String                 // genormaliseerde bundle ID
    let displayName: String
    let icon: NSImage?
    let pids: [pid_t]

    @Published var isActive = false
    @Published var pan: Float = 0 {        // -1 = links, 0 = midden, 1 = rechts
        didSet { sourceNode?.pan = pan }
    }
    @Published var volume: Float = 1.0 {
        didSet { if !isMuted { sourceNode?.volume = volume } }
    }
    @Published var isMuted = false {
        didSet { sourceNode?.volume = isMuted ? 0 : volume }
    }
    @Published var lastError: String?
    @Published var nowPlaying: NowPlaying?
    @Published var playbackRate: Double = 1.0

    private var tap: ProcessTap?
    private(set) var sourceNode: AVAudioSourceNode?

    init(id: String, displayName: String, icon: NSImage?, pids: [pid_t]) {
        self.id = id
        self.displayName = displayName
        self.icon = icon
        self.pids = pids
    }

    // MARK: - Soort app (bepaalt welke knoppen we tonen)

    enum MediaKind {
        case spotify, music, quicktime, vlc, tv, podcasts, other

        var scriptName: String? {
            switch self {
            case .spotify: return "Spotify"
            case .music: return "Music"
            case .quicktime: return "QuickTime Player"
            case .vlc: return "VLC"
            case .tv: return "TV"
            case .podcasts: return "Podcasts"
            case .other: return nil
            }
        }
    }

    var kind: MediaKind {
        let lowered = id.lowercased()
        if lowered.hasPrefix("com.spotify") { return .spotify }
        if lowered.hasPrefix("com.apple.music") { return .music }
        if lowered.hasPrefix("com.apple.quicktimeplayerx") { return .quicktime }
        if lowered.hasPrefix("org.videolan.vlc") { return .vlc }
        if lowered.hasPrefix("com.apple.tv") { return .tv }
        if lowered.hasPrefix("com.apple.podcasts") { return .podcasts }
        return .other
    }

    /// Echte pauze + skip mogelijk?
    var supportsRealPause: Bool { kind.scriptName != nil }
    var supportsSkip: Bool { kind == .spotify || kind == .music }
    var supportsTrackInfo: Bool { kind == .spotify || kind == .music }
    /// Alleen QuickTime ondersteunt extern instelbare afspeelsnelheid.
    var supportsRate: Bool { kind == .quicktime }

    // MARK: - Routing (tap + source node)

    func activate(engine: AVAudioEngine) {
        guard !isActive else { return }
        lastError = nil

        let objectIDs = pids.map { AudioObjectID.translatePID($0) }.filter { $0.isValid }
        guard !objectIDs.isEmpty else {
            lastError = "Geen audio-proces gevonden voor \(displayName)."
            return
        }

        let newTap = ProcessTap(processObjectIDs: objectIDs)
        do {
            try newTap.activate()
        } catch {
            lastError = error.localizedDescription
            return
        }
        tap = newTap

        let format = AVAudioFormat(standardFormatWithSampleRate: newTap.sampleRate, channels: 2)!
        let ring = newTap.ringBuffer
        let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard abl.count >= 2,
                  let leftData = abl[0].mData,
                  let rightData = abl[1].mData else { return noErr }
            let frames = Int(frameCount)
            let left = leftData.bindMemory(to: Float.self, capacity: frames)
            let right = rightData.bindMemory(to: Float.self, capacity: frames)
            ring.read(left: left, right: right, frameCount: frames)
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        node.pan = pan
        node.volume = isMuted ? 0 : volume
        sourceNode = node
        isActive = true
    }

    func deactivate(engine: AVAudioEngine) {
        guard isActive else { return }
        if let node = sourceNode {
            engine.detach(node)
            sourceNode = nil
        }
        tap?.invalidate()
        tap = nil
        isActive = false
    }

    // MARK: - Bron besturen via AppleScript

    func pauseSource() {
        if let app = kind.scriptName {
            runAppleScript("tell application \"\(app)\" to pause")
        } else {
            isMuted = true   // fallback: geen generieke pauze-API voor bijv. browsers
        }
    }

    func resumeSource() {
        if let app = kind.scriptName {
            runAppleScript("tell application \"\(app)\" to play")
        } else {
            isMuted = false
        }
    }

    func togglePlayPause() {
        if let playing = nowPlaying?.isPlaying {
            playing ? pauseSource() : resumeSource()
        } else if isMuted {
            resumeSource()
        } else {
            pauseSource()
        }
    }

    func nextTrack() {
        guard supportsSkip, let app = kind.scriptName else { return }
        runAppleScript("tell application \"\(app)\" to next track")
    }

    func previousTrack() {
        guard supportsSkip, let app = kind.scriptName else { return }
        runAppleScript("tell application \"\(app)\" to previous track")
    }

    func setRate(_ rate: Double) {
        guard supportsRate else { return }
        playbackRate = rate
        runAppleScript("""
        tell application "QuickTime Player"
            if (count of documents) > 0 then
                set rate of document 1 to \(rate)
            end if
        end tell
        """)
    }

    /// ±N seconden springen — werkt voor muziek én podcasts in Spotify/Music.
    var supportsSeek: Bool { kind == .spotify || kind == .music }

    func skip(by seconds: Int) {
        guard supportsSeek, let app = kind.scriptName else { return }
        runAppleScript("""
        tell application "\(app)"
            set newPos to (player position) + (\(seconds))
            if newPos < 0 then set newPos to 0
            set player position to newPos
        end tell
        """)
    }

    /// Speel een opgeslagen playlist af (alleen Spotify).
    func playPlaylist(_ uri: String) {
        guard kind == .spotify else { return }
        runAppleScript("tell application \"Spotify\" to play track \"\(uri)\"")
    }

    // MARK: - Now Playing metadata

    /// Haalt track/artiest/artwork op voor Spotify en Apple Music.
    func refreshNowPlaying() {
        guard supportsTrackInfo, let app = kind.scriptName else { return }
        let script: String
        if kind == .spotify {
            script = """
            tell application "Spotify"
                set t to name of current track
                set a to artist of current track
                set u to artwork url of current track
                set s to player state as string
                return t & "\\n" & a & "\\n" & u & "\\n" & s
            end tell
            """
        } else {
            script = """
            tell application "Music"
                set t to name of current track
                set a to artist of current track
                set s to player state as string
                return t & "\\n" & a & "\\n\\n" & s
            end tell
            """
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var error: NSDictionary?
            guard let result = NSAppleScript(source: script)?.executeAndReturnError(&error),
                  error == nil,
                  let raw = result.stringValue else { return }
            let parts = raw.components(separatedBy: "\n")
            guard parts.count >= 4 else { return }
            let info = NowPlaying(
                track: parts[0].isEmpty ? nil : parts[0],
                artist: parts[1].isEmpty ? nil : parts[1],
                artworkURL: parts[2].isEmpty ? nil : URL(string: parts[2]),
                isPlaying: parts[3].lowercased().contains("playing")
            )
            DispatchQueue.main.async {
                if self?.nowPlaying != info { self?.nowPlaying = info }
            }
        }
    }

    private func runAppleScript(_ source: String) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            if let error {
                DispatchQueue.main.async {
                    self?.lastError = "AppleScript: \(error[NSAppleScript.errorMessage] ?? "onbekende fout")"
                }
            }
        }
    }
}
