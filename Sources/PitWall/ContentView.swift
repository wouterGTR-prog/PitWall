import SwiftUI
import AppKit

struct ContentView: View {
    @ObservedObject var audioManager: AudioManager
    @ObservedObject var pomodoro: PomodoroTimer
    @ObservedObject var todoStore: TodoStore
    @ObservedObject var loginItem: LoginItemManager
    @ObservedObject var playlistStore: PlaylistStore
    var onShowHelp: (() -> Void)? = nil
    @State private var newTodoText = ""

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)

            Divider().opacity(0.4)

            ScrollView {
                VStack(spacing: 20) {
                    banners
                    sectionCard("Audio", icon: "waveform") { audioContent }
                    sectionCard("To-do", icon: "checklist") { todoContent }
                    sectionCard("Pomodoro", icon: "timer") { pomodoroContent }
                }
                .padding(18)
            }
            .frame(maxHeight: 560)

            Divider().opacity(0.4)

            footer
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
        }
        .frame(width: 400)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "flag.checkered")
                .font(.system(size: 16, weight: .semibold))
            Text("PitWall")
                .font(.system(size: 16, weight: .bold))
            Spacer()
            Button {
                onShowHelp?()
            } label: {
                Image(systemName: "questionmark.circle")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Uitleg: wat kan PitWall en waarom werkt het?")
            Button {
                audioManager.refreshProcesses()
                audioManager.refreshNowPlaying()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Ververs")
            Toggle("", isOn: $audioManager.masterEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .help("PitWall aan/uit — uit = alle routing stopt, audio loopt weer normaal")
        }
    }

    // MARK: - Banners

    @ViewBuilder
    private var banners: some View {
        if !audioManager.masterEnabled {
            banner(icon: "pause.circle.fill",
                   text: "PitWall staat uit — audio loopt normaal via macOS",
                   tint: .secondary)
        }
        if let message = audioManager.statusMessage {
            HStack(spacing: 8) {
                Image(systemName: "speaker.slash.fill").foregroundStyle(.orange)
                Text(message).font(.callout)
                Spacer()
                Button("Hervat") { audioManager.unmuteAll() }
                    .controlSize(.small)
            }
            .padding(12)
            .background(Color.orange.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private func banner(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(text).font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .padding(12)
        .background(Color.primary.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Sectie-kaart

    private func sectionCard<Content: View>(
        _ title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
            }
            .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Audio

    @ViewBuilder
    private var audioContent: some View {
        if audioManager.channels.isEmpty {
            emptyState(icon: "speaker.zzz",
                       text: "Geen apps die nu audio afspelen.\nStart bijv. Spotify of een video en klik op ⟳.")
        } else {
            VStack(spacing: 10) {
                ForEach(audioManager.channels) { channel in
                    NowPlayingRow(channel: channel, audioManager: audioManager, playlistStore: playlistStore)
                }
            }
        }
    }

    // MARK: - To-do

    private var todoContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("Nieuwe taak…", text: $newTodoText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { submitTodo() }
                Button { submitTodo() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .frame(width: 24, height: 24)
                        .background(Color.accentColor)
                        .foregroundStyle(.white)
                        .clipShape(Circle())
                }
                .buttonStyle(.borderless)
                .disabled(newTodoText.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if todoStore.items.isEmpty {
                emptyState(icon: "checkmark.circle", text: "Nog geen taken — lekker rustig.")
            } else {
                VStack(spacing: 6) {
                    ForEach(todoStore.items) { item in
                        HStack(spacing: 10) {
                            Button { todoStore.toggle(item) } label: {
                                Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(item.done ? Color.green : Color.secondary)
                            }
                            .buttonStyle(.borderless)
                            Text(item.text)
                                .strikethrough(item.done)
                                .foregroundStyle(item.done ? Color.secondary : Color.primary)
                                .lineLimit(2)
                            Spacer()
                            Button { todoStore.remove(item) } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Verwijder")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.primary.opacity(0.045))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
                if todoStore.items.contains(where: { $0.done }) {
                    Button("Wis afgevinkte taken") { todoStore.clearDone() }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func submitTodo() {
        todoStore.add(newTodoText)
        newTodoText = ""
    }

    // MARK: - Pomodoro

    private var pomodoroContent: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                Text(pomodoro.timeString)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                VStack(alignment: .leading, spacing: 3) {
                    Text(pomodoro.phase.rawValue)
                        .font(.callout.weight(.medium))
                    Text("Afgerond vandaag: \(pomodoro.completedPomodoros) 🍅")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }

            HStack(spacing: 8) {
                if pomodoro.isRunning {
                    Button {
                        pomodoro.pause()
                    } label: {
                        Label("Pauzeer", systemImage: "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    Button {
                        pomodoro.start()
                    } label: {
                        Label("Start", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button {
                    pomodoro.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .help("Reset")
            }

            HStack(spacing: 16) {
                Stepper("Focus \(pomodoro.workMinutes) min", value: $pomodoro.workMinutes, in: 5...90, step: 5)
                Stepper("Pauze \(pomodoro.breakMinutes) min", value: $pomodoro.breakMinutes, in: 1...30)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .disabled(pomodoro.isRunning)
        }
        .padding(14)
        .background(Color.primary.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 14) {
            Toggle("Auto-mute", isOn: $audioManager.autoMuteEnabled)
                .toggleStyle(.checkbox)
                .font(.caption)
                .help("Pauzeer alles bij AirPods-disconnect, slaapstand of vergrendeld scherm")
            Toggle("Start bij login", isOn: Binding(
                get: { loginItem.startsAtLogin },
                set: { _ in loginItem.toggle() }
            ))
                .toggleStyle(.checkbox)
                .font(.caption)
            Spacer()
            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("PitWall afsluiten")
        }
    }

    private func emptyState(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(.tertiary)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
    }
}

// MARK: - Now Playing-stijl rij per app

struct NowPlayingRow: View {
    @ObservedObject var channel: AudioChannel
    let audioManager: AudioManager
    @ObservedObject var playlistStore: PlaylistStore
    @State private var expanded = false
    @State private var newPlaylistLink = ""

    private let speedOptions: [Double] = [0.5, 1.0, 1.25, 1.5, 2.0]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                artwork

                VStack(alignment: .leading, spacing: 3) {
                    Text(channel.nowPlaying?.track ?? channel.displayName)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        if channel.isActive {
                            Circle().fill(Color.green).frame(width: 6, height: 6)
                        }
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Button { channel.togglePlayPause() } label: {
                    Image(systemName: playPauseSymbol)
                        .font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .help(channel.supportsRealPause
                      ? "Afspelen/pauzeren"
                      : "Deze app kan niet echt pauzeren — dit mute't het kanaal")

                if channel.supportsSkip {
                    Button { channel.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.borderless)
                }

                Button { withAnimation(.easeInOut(duration: 0.15)) { expanded.toggle() } } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                .buttonStyle(.borderless)
            }
            .padding(12)

            if expanded {
                Divider().padding(.horizontal, 12).opacity(0.4)

                VStack(spacing: 12) {
                    HStack {
                        Toggle("Links/rechts routing", isOn: Binding(
                            get: { channel.isActive },
                            set: { _ in audioManager.toggleChannel(channel) }
                        ))
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.caption)
                        Spacer()
                        if channel.supportsSeek {
                            Button { channel.skip(by: -15) } label: {
                                Image(systemName: "gobackward.15")
                                    .font(.system(size: 13))
                            }
                            .buttonStyle(.borderless)
                            .help("15 seconden terug (handig bij podcasts)")
                            Button { channel.skip(by: 15) } label: {
                                Image(systemName: "goforward.15")
                                    .font(.system(size: 13))
                            }
                            .buttonStyle(.borderless)
                            .help("15 seconden vooruit")
                        }
                        if channel.supportsRate {
                            Picker("", selection: Binding(
                                get: { channel.playbackRate },
                                set: { channel.setRate($0) }
                            )) {
                                ForEach(speedOptions, id: \.self) { speed in
                                    Text("\(speed, specifier: "%g")×").tag(speed)
                                }
                            }
                            .pickerStyle(.menu)
                            .controlSize(.small)
                            .labelsHidden()
                            .frame(width: 80)
                        }
                    }

                    if channel.kind == .spotify {
                        playlistSection
                    }

                    if channel.isActive {
                        HStack(spacing: 10) {
                            Text("L").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                            Slider(value: Binding(
                                get: { Double(channel.pan) },
                                set: { channel.pan = Float($0) }
                            ), in: -1...1)
                            Text("R").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        }
                        HStack(spacing: 10) {
                            Button { channel.isMuted.toggle() } label: {
                                Image(systemName: channel.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(channel.isMuted ? Color.red : Color.secondary)
                            }
                            .buttonStyle(.borderless)
                            Slider(value: Binding(
                                get: { Double(channel.volume) },
                                set: { channel.volume = Float($0) }
                            ), in: 0...1)
                        }
                    }

                    if let error = channel.lastError {
                        Text(error).font(.caption2).foregroundStyle(.red)
                    }
                }
                .padding(12)
            }
        }
        .background(Color.primary.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PLAYLISTS")
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(.secondary)

            if playlistStore.playlists.isEmpty {
                Text("Plak hieronder een Spotify playlist-link voor een snelkoppeling.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 5) {
                    ForEach(playlistStore.playlists) { playlist in
                        HStack(spacing: 8) {
                            Button {
                                channel.playPlaylist(playlist.uri)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "play.circle.fill")
                                        .foregroundStyle(Color.green)
                                    Text(playlist.name)
                                        .font(.caption)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(.borderless)
                            Spacer()
                            Button { playlistStore.remove(playlist) } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Verwijder snelkoppeling")
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            HStack(spacing: 6) {
                TextField("Spotify playlist-link…", text: $newPlaylistLink)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                    .onSubmit { submitPlaylist() }
                Button { submitPlaylist() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                }
                .controlSize(.small)
                .disabled(newPlaylistLink.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            if let error = playlistStore.lastError {
                Text(error).font(.caption2).foregroundStyle(.red)
            }
        }
    }

    private func submitPlaylist() {
        playlistStore.add(link: newPlaylistLink)
        if playlistStore.lastError == nil { newPlaylistLink = "" }
    }

    private var subtitle: String {
        if let artist = channel.nowPlaying?.artist {
            return artist
        }
        return channel.isActive ? "Routing actief" : "Tik ▾ voor routing"
    }

    private var playPauseSymbol: String {
        if let playing = channel.nowPlaying?.isPlaying {
            return playing ? "pause.fill" : "play.fill"
        }
        return channel.isMuted ? "play.fill" : "pause.fill"
    }

    @ViewBuilder
    private var artwork: some View {
        Group {
            if let url = channel.nowPlaying?.artworkURL {
                AsyncImage(url: url) { image in
                    image.resizable()
                } placeholder: {
                    fallbackIcon
                }
            } else {
                fallbackIcon
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private var fallbackIcon: some View {
        if let icon = channel.icon {
            Image(nsImage: icon).resizable()
        } else {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.secondary.opacity(0.15))
                .overlay(Image(systemName: "waveform").foregroundStyle(.secondary))
        }
    }
}
