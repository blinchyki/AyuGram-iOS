import Foundation
import SwiftSignalKit
import TelegramCore
import AccountContext
import UniversalMediaPlayer
import SGSimpleSettings
import AyuSpotify

final class AyuGramNowPlayingPublisher {
    static let shared = AyuGramNowPlayingPublisher()

    private struct Track: Equatable {
        let title: String
        let artist: String
        let source: String
        let duration: Int
        let uri: String

        var key: String {
            return self.source + "|" + self.title.lowercased() + "|" + self.artist.lowercased()
        }
    }

    private var disposable: Disposable?
    private var accountId: Int64?
    private var current: Track?
    private var sent: Track?
    private var sentAt: Double = 0.0
    private var generation: UInt64 = 0
    private var attachment: UInt64 = 0
    private var queuedWrites: [(account: Int64, value: AyuGramProfileNowPlaying?, generation: UInt64)] = []
    private var writing = false
    private var pendingTimer: SwiftSignalKit.Timer?
    private var heartbeatTimer: SwiftSignalKit.Timer?
    private var covers: [String: String] = [:]
    private var settingsObserver: NSObjectProtocol?
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10.0
        self.session = URLSession(configuration: config)
    }

    func attach(context: AccountContext) {
        let accountId = context.account.peerId.id._internalGetInt64Value()
        if self.accountId == accountId, self.disposable != nil {
            return
        }
        self.cancelPending()
        self.attachment &+= 1
        let attachment = self.attachment
        if let previous = self.accountId, previous != accountId, self.sent != nil {
            self.enqueue(accountId: previous, value: nil)
        }
        self.accountId = accountId
        self.sent = nil
        self.current = nil
        self.disposable?.dispose()
        let telegram: Signal<Track?, NoError> = context.sharedContext.mediaManager.globalMediaPlayerState
        |> map { value -> Track? in
            guard let (owner, stateOrLoading, _) = value, owner.peerId.id._internalGetInt64Value() == accountId, case let .state(state) = stateOrLoading else {
                return nil
            }
            guard case .playing = state.status.status else {
                return nil
            }
            guard let displayData = state.item.displayData, case let .music(title, performer, _, _, _) = displayData else {
                return nil
            }
            let cleanTitle = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if cleanTitle.isEmpty {
                return nil
            }
            let duration = state.status.duration.isFinite ? Int(state.status.duration) : 0
            return Track(title: cleanTitle, artist: (performer ?? "").trimmingCharacters(in: .whitespacesAndNewlines), source: "telegram", duration: duration, uri: "")
        }
        let external: Signal<Track?, NoError> = AyuSpotify.shared.stateSignal
        |> map { state -> Track? in
            guard let state, !state.isPaused, !state.track.isAdvertisement, !state.track.isEpisode, !state.track.name.isEmpty else {
                return nil
            }
            let source = state.track.uri.hasPrefix("applemusic:") ? "applemusic" : "spotify"
            return Track(title: state.track.name, artist: state.track.artist, source: source, duration: state.track.durationMs / 1000, uri: state.track.uri)
        }
        self.disposable = (combineLatest(telegram, external)
        |> map { telegram, external -> Track? in
            return telegram ?? external
        }
        |> distinctUntilChanged
        |> deliverOnMainQueue).start(next: { [weak self] track in
            guard let self, self.attachment == attachment else {
                return
            }
            self.update(track: track)
        })
        if self.settingsObserver == nil {
            self.settingsObserver = NotificationCenter.default.addObserver(forName: Notification.Name("AyuGram.ProfileNowPlaying.didChange"), object: nil, queue: .main, using: { [weak self] _ in
                self?.settingsChanged()
            })
        }
    }

    private func cancelPending() {
        self.generation &+= 1
        self.pendingTimer?.invalidate()
        self.pendingTimer = nil
        self.heartbeatTimer?.invalidate()
        self.heartbeatTimer = nil
    }

    private func enqueue(accountId: Int64, value: AyuGramProfileNowPlaying?) {
        self.queuedWrites.removeAll { $0.account == accountId && ($0.value != nil || value == nil) }
        self.queuedWrites.append((accountId, value, self.generation))
        self.drainWrites()
    }

    private func drainWrites() {
        guard !self.writing else {
            return
        }
        while !self.queuedWrites.isEmpty {
            let write = self.queuedWrites.removeFirst()
            if write.value != nil && (self.generation != write.generation || self.accountId != write.account || !AyuGramSettings.shared.extra.profileNowPlaying) {
                continue
            }
            if write.value != nil {
                self.sent = self.current
                self.sentAt = Date().timeIntervalSince1970
            }
            self.writing = true
            AyuGramProfileRelay.shared.setNowPlaying(accountId: write.account, value: write.value, completion: { [weak self] success in
                guard let self else {
                    return
                }
                if !success && write.value != nil && self.accountId == write.account {
                    self.sent = nil
                }
                self.writing = false
                self.drainWrites()
            })
            return
        }
    }

    func settingsChanged() {
        self.sent = nil
        self.update(track: self.current)
        if !AyuGramSettings.shared.extra.profileNowPlaying, let accountId = self.accountId {
            self.enqueue(accountId: accountId, value: nil)
        }
    }

    private func update(track: Track?) {
        self.current = track
        self.cancelPending()
        let generation = self.generation
        guard AyuGramSettings.shared.extra.profileNowPlaying else {
            return
        }
        let delay: Double = track == nil ? 30.0 : 3.0
        let timer = SwiftSignalKit.Timer(timeout: delay, repeat: false, completion: { [weak self] in
            guard let self, self.generation == generation else {
                return
            }
            self.commit()
        }, queue: Queue.mainQueue())
        self.pendingTimer = timer
        timer.start()
    }

    private func commit() {
        self.pendingTimer = nil
        guard AyuGramSettings.shared.extra.profileNowPlaying, let accountId = self.accountId else {
            return
        }
        let now = Date().timeIntervalSince1970
        guard let track = self.current else {
            if self.sent != nil {
                self.sent = nil
                self.enqueue(accountId: accountId, value: nil)
            }
            return
        }
        let generation = self.generation
        let elapsed = self.sent == track ? max(0, now - self.sentAt) : 0
        let recent = self.sent == track && elapsed < 9.0 * 60.0
        self.heartbeatTimer?.invalidate()
        let heartbeat = SwiftSignalKit.Timer(timeout: 10.0 * 60.0 - (recent ? elapsed : 0), repeat: false, completion: { [weak self] in
            guard let self, self.generation == generation else {
                return
            }
            self.commit()
        }, queue: Queue.mainQueue())
        self.heartbeatTimer = heartbeat
        heartbeat.start()
        if recent {
            return
        }
        self.resolveCover(track: track, completion: { [weak self] cover in
            guard let self, self.generation == generation, self.current == track, self.accountId == accountId, AyuGramSettings.shared.extra.profileNowPlaying else {
                return
            }
            let value = AyuGramProfileNowPlaying(title: track.title, artist: track.artist, cover: cover, source: track.source, duration: track.duration, at: now * 1000.0)
            self.enqueue(accountId: accountId, value: value)
        })
    }

    private func resolveCover(track: Track, completion: @escaping (String?) -> Void) {
        if let cached = self.covers[track.key] {
            completion(cached.isEmpty ? nil : cached)
            return
        }
        if !track.uri.isEmpty, let direct = AyuSpotify.shared.artworkURLString(uri: track.uri) {
            self.covers[track.key] = direct
            completion(direct)
            return
        }
        let finish: (String?) -> Void = { [weak self] cover in
            self?.covers[track.key] = cover ?? ""
            completion(cover)
        }
        self.resolveSpotifyCover(track: track, completion: { [weak self] cover in
            guard let self else {
                completion(cover)
                return
            }
            if let cover {
                finish(cover)
                return
            }
            self.resolveCatalogCover(track: track, country: nil, completion: { [weak self] cover in
                guard let self else {
                    completion(cover)
                    return
                }
                if let cover {
                    finish(cover)
                    return
                }
                let region = (Locale.current.regionCode ?? "").lowercased()
                let fallback = region.isEmpty || region == "us" ? "ua" : region
                self.resolveCatalogCover(track: track, country: fallback, completion: finish)
            })
        })
    }

    private func resolveSpotifyCover(track: Track, completion: @escaping (String?) -> Void) {
        let prefix = "spotify:track:"
        guard track.uri.hasPrefix(prefix) else {
            completion(nil)
            return
        }
        let id = String(track.uri.dropFirst(prefix.count))
        guard !id.isEmpty, id.allSatisfy({ $0.isLetter || $0.isNumber }), var components = URLComponents(string: "https://open.spotify.com/oembed") else {
            completion(nil)
            return
        }
        components.queryItems = [URLQueryItem(name: "url", value: "https://open.spotify.com/track/" + id)]
        guard let url = components.url else {
            completion(nil)
            return
        }
        self.session.dataTask(with: url, completionHandler: { data, _, _ in
            var cover: String?
            if let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let thumbnail = object["thumbnail_url"] as? String, thumbnail.hasPrefix("https://") {
                cover = thumbnail
            }
            DispatchQueue.main.async {
                completion(cover)
            }
        }).resume()
    }

    private func resolveCatalogCover(track: Track, country: String?, completion: @escaping (String?) -> Void) {
        let term = [track.artist, track.title].filter { !$0.isEmpty }.joined(separator: " ")
        guard var components = URLComponents(string: "https://itunes.apple.com/search") else {
            completion(nil)
            return
        }
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "1")
        ]
        if let country {
            components.queryItems?.append(URLQueryItem(name: "country", value: country))
        }
        guard let url = components.url else {
            completion(nil)
            return
        }
        self.session.dataTask(with: url, completionHandler: { data, _, _ in
            var cover: String?
            if let data, let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let results = object["results"] as? [[String: Any]], let first = results.first, let artwork = first["artworkUrl100"] as? String, artwork.hasPrefix("https://") {
                cover = artwork.replacingOccurrences(of: "100x100bb", with: "600x600bb")
            }
            DispatchQueue.main.async {
                completion(cover)
            }
        }).resume()
    }
}
