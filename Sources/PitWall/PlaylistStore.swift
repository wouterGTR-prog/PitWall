import Foundation
import Combine

struct SpotifyPlaylist: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var uri: String

    init(name: String, uri: String) {
        self.id = UUID()
        self.name = name
        self.uri = uri
    }
}

/// Favoriete Spotify-playlists als snelkoppelingen.
/// Spotify's AppleScript-API kan geen playlists uitlezen (dat vereist de Web API
/// met OAuth), dus de gebruiker plakt eenmalig een link; de naam halen we
/// automatisch op via Spotify's publieke oEmbed-endpoint (geen login nodig).
final class PlaylistStore: ObservableObject {
    @Published var playlists: [SpotifyPlaylist] = [] {
        didSet { save() }
    }
    @Published var lastError: String?

    private var fileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = support.appendingPathComponent("PitWall", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("playlists.json")
    }

    init() {
        load()
    }

    /// Accepteert open.spotify.com-links én spotify:playlist:-URI's.
    func add(link: String) {
        lastError = nil
        guard let uri = Self.parseURI(from: link) else {
            lastError = "Geen geldige Spotify playlist-link."
            return
        }
        guard !playlists.contains(where: { $0.uri == uri }) else {
            lastError = "Deze playlist staat er al in."
            return
        }
        let playlist = SpotifyPlaylist(name: "Playlist laden…", uri: uri)
        playlists.append(playlist)
        fetchName(for: playlist)
    }

    func remove(_ playlist: SpotifyPlaylist) {
        playlists.removeAll { $0.id == playlist.id }
    }

    static func parseURI(from input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)

        // spotify:playlist:ID
        if trimmed.hasPrefix("spotify:playlist:") {
            return trimmed
        }

        // https://open.spotify.com/playlist/ID?si=... (evt. met taalcode in het pad)
        if let range = trimmed.range(of: "open.spotify.com") {
            let path = trimmed[range.upperBound...]
            let components = path.split(separator: "/").map(String.init)
            if let index = components.firstIndex(of: "playlist"), index + 1 < components.count {
                let rawID = components[index + 1]
                let id = rawID.split(separator: "?").first.map(String.init) ?? rawID
                guard !id.isEmpty else { return nil }
                return "spotify:playlist:\(id)"
            }
        }
        return nil
    }

    /// Naam ophalen via het publieke oEmbed-endpoint (geen authenticatie nodig).
    private func fetchName(for playlist: SpotifyPlaylist) {
        let id = playlist.uri.split(separator: ":").last.map(String.init) ?? ""
        guard let url = URL(string: "https://open.spotify.com/oembed?url=https://open.spotify.com/playlist/\(id)") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self,
                  let data,
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let title = object["title"] as? String, !title.isEmpty else {
                DispatchQueue.main.async { [weak self] in
                    self?.rename(playlist.id, to: "Spotify playlist")
                }
                return
            }
            DispatchQueue.main.async {
                self.rename(playlist.id, to: title)
            }
        }.resume()
    }

    private func rename(_ id: UUID, to name: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].name = name
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([SpotifyPlaylist].self, from: data) else { return }
        playlists = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(playlists) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
