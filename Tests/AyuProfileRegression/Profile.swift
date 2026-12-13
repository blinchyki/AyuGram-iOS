import Foundation

extension AyuGramProfileRelay {
    func runLayoutReadRegression() {
        func entry(_ id: Int64, _ version: Double, _ radius: Double?) -> AyuGramProfileEntry {
            var profile = AyuGramProfileEntry(id: id, nfts: [], usernames: [], background: nil, bubbles: false, updatedAt: version)
            if let radius {
                profile.style = AyuGramProfileStyle.from(json: ["layout": ["s0": ["cornerRadius": radius]]])
            }
            return profile
        }
        let first = entry(11, 100, 10)
        let saved = entry(11, 200, 0)
        let second = entry(12, 100, 24)
        self.pending = [11, 12]
        self.apply(entry: first)
        precondition(self.pending == [12])
        self.pending.removeAll()
        self.inFlight = [11, 12]
        self.apply(entry: saved)
        self.etags["11,12"] = "stale"
        self.finish(ids: [11, 12], entries: [12: second], retry: false)
        precondition(self.entries[11] == saved && self.entries[12] == second)
        precondition(self.inFlight.isEmpty && self.supersededLayoutReads.isEmpty && self.etags["11,12"] == nil)
        self.finish(ids: [11], entries: [11: first], retry: false)
        precondition(self.entries[11] == saved)
        let later = entry(11, 300, 35)
        self.finish(ids: [11], entries: [11: later], retry: false)
        precondition(self.entries[11] == later)
        self.inFlight.insert(11)
        self.apply(entry: entry(11, 400, nil))
        self.finish(ids: [11], entries: [11: later], retry: false)
        precondition(self.entries[11] == nil)
        self.finish(ids: [12], entries: [:], retry: false)
        precondition(self.entries[12] == nil)
        print("Profile: stale batched reads, older layout, fresh edits and deletions passed")
    }
}

enum ProfileRegression {
    static func run() throws {
        let designer = AyuGramProfileDesigner.shared
        let relay = AyuGramProfileRelay.shared
        let id: Int64 = 42
        let sticker = AyuGramProfileLayoutItem(x: 0.15, y: 0.6, scale: 1.3, alpha: 0.3, hidden: true)
        let old = AyuGramProfileBackground(isVideo: false, url: "original", width: 100, height: 100, mime: "image/jpeg", size: 1, duration: nil, updatedAt: 0)
        let slots = Set(AyuGramProfileLayoutItem.stickerSlots)
        relay.stickers = Dictionary(uniqueKeysWithValues: slots.map { ($0, old) })

        func stage(_ key: String, video: Bool = false) throws -> URL {
            let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try Data([1]).write(to: file)
            defer { try? FileManager.default.removeItem(at: file) }
            precondition(designer.stageSticker(slot: key, file: file, isVideo: video, mime: video ? "video/mp4" : "image/jpeg", width: 200, height: 100))
            let preview = designer.stickerPreviews[key]!
            precondition(preview.aspect == 2 && preview.isVideo == video && FileManager.default.fileExists(atPath: preview.url.path))
            return preview.url
        }

        func save(_ account: Int64) -> Bool? {
            var success: Bool?
            designer.save(accountId: account, baseStyle: .standard, progress: { precondition((0...1).contains($0)) }, completion: { success = $0 })
            return success
        }

        let legacy = try JSONDecoder().decode(AyuGramProfileLayoutItem.self, from: Data(#"{"x":0,"y":0,"scale":1,"alpha":1,"hidden":false}"#.utf8))
        precondition(legacy.isIdentity && legacy.cornerRadius == nil && legacy.jsonObject["cornerRadius"] == nil)
        let corners: [String: Any] = [
            "s0": ["cornerRadius": 0],
            "s1": ["cornerRadius": 70],
            "s2": ["cornerRadius": 16],
            "s3": ["cornerRadius": -1],
            "s4": ["cornerRadius": true],
            "s5": ["cornerRadius": "2"],
            "avatar": ["cornerRadius": 42],
            "nowplaying": ["x": 0.003]
        ]
        let decoded = AyuGramProfileStyle.from(json: ["layout": corners])!
        precondition(decoded.layout?.count == 4 && decoded.layoutItem("s0").cornerRadius == 0)
        precondition(decoded.layoutItem("s1").cornerRadius == 64 && decoded.layoutItem("s3").cornerRadius == 0)
        precondition(decoded.layoutItem("nowplaying").x == 0.003 && decoded.layoutItem("avatar").isIdentity)
        let cached = try JSONDecoder().decode(AyuGramProfileStyle.self, from: JSONEncoder().encode(decoded))
        let wire = try JSONSerialization.jsonObject(with: JSONSerialization.data(withJSONObject: decoded.jsonObject))
        precondition(cached == decoded && AyuGramProfileStyle.from(json: wire) == decoded)
        designer.begin(peerId: id, layout: [:], stickerSlots: slots)
        designer.update("s0") { $0.cornerRadius = 0 }
        designer.update("s1") { $0.cornerRadius = 24 }
        designer.update("title") { $0.cornerRadius = 24 }
        designer.update("s1") { $0.x = 0.123; $0.scale = 1.2; $0.alpha = 0.6 }
        precondition(designer.item("title").isIdentity && designer.item("s0").cornerRadius == 0 && designer.item("s1").cornerRadius == 24)
        designer.applyPreset(id: "compact")
        precondition(designer.item("s0").cornerRadius == 0 && designer.item("s1").cornerRadius == 24)
        relay.dropLayout = true
        precondition(save(id) == false && designer.hasChanges && !designer.saving)
        relay.dropLayout = false
        precondition(save(id) == true && !designer.hasChanges)
        let saved = AyuGramProfileStyle.from(json: relay.lastPatch!.jsonObject["style"])!
        precondition(saved.layout == designer.draft && relay.lastPatch!.jsonObject.count == 1)
        designer.update("s0") { $0.cornerRadius = 16 }
        precondition(designer.draft["s0"] == nil && designer.item("s1").x == 0.123)
        designer.revert()
        precondition(designer.item("s0").cornerRadius == 0 && designer.item("s1").cornerRadius == 24)
        designer.end()
        relay.requests = []
        print("Profile: per-sticker corners, legacy cache, layout precision, save echo, reset and revert passed")

        designer.begin(peerId: id, layout: ["s0": sticker], stickerSlots: slots)
        for preset in AyuGramProfileDesigner.presets {
            designer.applyPreset(preset)
            precondition(designer.draft["s0"] == sticker)
            precondition(designer.draft == preset.applying(to: ["s0": sticker]))
        }
        var base = AyuGramProfileStyle.standard
        base.layout = designer.draft
        base.accent = 0x101010
        let reset = AyuGramProfileDesigner.resetStyle(base)
        precondition(reset.layout == ["s0": sticker] && reset.accent == nil && reset == AyuGramProfileDesigner.resetStyle(reset))
        designer.resetAll()
        precondition(designer.draft == ["s0": sticker] && !designer.hasChanges)
        precondition(designer.freeStickerSlot() == nil)
        designer.removeSticker("s0")
        precondition(designer.freeStickerSlot() == "s0")
        let draft = try stage("s0")
        precondition(designer.freeStickerSlot() == nil && designer.removedStickers.isEmpty)
        precondition(save(id + 1) == false && relay.requests.isEmpty)
        designer.revert()
        precondition(!designer.hasChanges && !FileManager.default.fileExists(atPath: draft.path))
        designer.removeSticker("s0")
        let replacement = try stage("s0", video: true)
        designer.end()
        precondition(relay.requests.isEmpty && relay.stickers["s0"] == old)
        precondition(!FileManager.default.fileExists(atPath: replacement.path))

        designer.begin(peerId: id, layout: ["s0": sticker], stickerSlots: slots)
        for key in ["s0", "s1", "s2", "s3"] { designer.removeSticker(key) }
        let accepted = try stage("s0", video: true)
        let pending = try stage("s1")
        designer.update("s0") { $0.cornerRadius = 0 }
        designer.update("s1") { $0.cornerRadius = 30 }
        relay.failedSlot = "s1"
        precondition(save(id) == false && !designer.saving && designer.hasPublishedMedia)
        precondition(relay.requests == ["upload s0", "upload s1"] && relay.stickers["s2"] == old)
        precondition(!FileManager.default.fileExists(atPath: accepted.path) && FileManager.default.fileExists(atPath: pending.path))
        relay.failedSlot = nil
        precondition(save(id) == true && !designer.hasChanges && !designer.hasPublishedMedia)
        precondition(relay.requests == ["upload s0", "upload s1", "upload s1", "layout"])
        precondition(!FileManager.default.fileExists(atPath: pending.path))
        let body = relay.lastPatch!.jsonObject
        let layout = AyuGramProfileStyle.from(json: body["style"])?.layout
        precondition(layout?["s0"]?.cornerRadius == 0 && layout?["s1"]?.cornerRadius == 30)
        let removals = body["stickers"] as! [String: NSNull]
        precondition(Set(removals.keys) == ["s2", "s3"] && body["style"] != nil)
        precondition(relay.stickers["s0"]?.isVideo == true && relay.stickers["s1"]?.isVideo == false)
        precondition(relay.stickers["s2"] == nil && relay.stickers["s3"] == nil)
        designer.end()

        designer.begin(peerId: id, layout: [:], stickerSlots: Set(relay.stickers.keys))
        let fresh = try stage("s2")
        designer.removeSticker("s2")
        precondition(!designer.hasChanges && !FileManager.default.fileExists(atPath: fresh.path))
        relay.holdUpdate = true
        designer.setBlurFromAvatar(true)
        precondition(save(id) == nil && designer.saving)
        precondition(save(id) == false)
        designer.resetAll()
        precondition(designer.blurFromAvatar)
        designer.end()
        designer.begin(peerId: id + 1, layout: [:])
        designer.setBlurFromAvatar(true)
        relay.updateCompletion?()
        precondition(designer.hasChanges && designer.activePeerId == id + 1)
        designer.end()
        print("Profile: presets, staged replacement, discard, retry, batch removal and stale sessions passed")
    }
}

extension AyuGramNowPlayingPublisher {
    func runRegression() {
        let relay = AyuGramProfileRelay.shared
        relay.requests = []
        let track = Track(title: "A", artist: "Artist", source: "telegram", duration: 10, uri: "")
        self.accountId = 42
        self.update(track: track)
        self.pendingTimer!.fire()
        let staleCover = self.coverCallback!
        let staleHeartbeat = self.heartbeatTimer!
        AyuGramSettings.shared.extra.profileNowPlaying = false
        self.settingsChanged()
        staleCover(nil)
        staleHeartbeat.fire()
        precondition(relay.requests == ["42 DELETE"])

        AyuGramSettings.shared.extra.profileNowPlaying = true
        self.settingsChanged()
        self.pendingTimer!.fire()
        staleCover(nil)
        precondition(relay.requests == ["42 DELETE"])
        self.coverCallback!(nil)
        precondition(relay.requests == ["42 DELETE", "42 A"])
        AyuGramSettings.shared.extra.profileNowPlaying = false
        self.settingsChanged()
        precondition(relay.requests == ["42 DELETE", "42 A"])
        relay.nowPlayingCompletion!(true)
        precondition(relay.requests == ["42 DELETE", "42 A", "42 DELETE"])

        AyuGramSettings.shared.extra.profileNowPlaying = true
        self.settingsChanged()
        self.pendingTimer!.fire()
        self.accountId = 43
        self.coverCallback!(nil)
        precondition(relay.requests.count == 3)
        self.update(track: track)
        self.pendingTimer!.fire()
        self.coverCallback!(nil)
        let another = Track(title: "B", artist: "", source: "telegram", duration: 10, uri: "")
        self.update(track: another)
        self.pendingTimer!.fire()
        self.coverCallback!(nil)
        self.update(track: nil)
        relay.nowPlayingCompletion!(true)
        precondition(relay.requests.last == "43 A")
        self.update(track: another)
        self.pendingTimer!.fire()
        self.coverCallback!(nil)
        precondition(relay.requests.suffix(2) == ["43 A", "43 B"])
        relay.nowPlayingCompletion!(true)
        print("Now Playing: stale cover, disabled timer, account switch and in-flight PUT/DELETE order passed")
    }
}

try AvatarBlurRegression.main()
AyuGramProfileRelay.shared.runLayoutReadRegression()
try ProfileRegression.run()
AyuGramNowPlayingPublisher.shared.runRegression()
