import Foundation

typealias Backup = AyuGramSettingsBackup
let manager = FileManager.default
let group = UserDefaults(suiteName: APP_GROUP_IDENTIFIER)!
defer {
    testDefaults.removePersistentDomain(forName: testDomain)
    group.removePersistentDomain(forName: APP_GROUP_IDENTIFIER)
}

func writeFixture(_ path: String, _ data: Data) throws {
    let url = support.appendingPathComponent(path)
    try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try data.write(to: url)
}

func archive(_ data: [String: Any]) throws -> URL {
    let url = sandbox.appendingPathComponent(UUID().uuidString + ".ayugramconfig")
    try PropertyListSerialization.data(fromPropertyList: data, format: .binary, options: 0).write(to: url)
    return url
}

let extra = "swiftgram.ayuGram.extra.v1"
let sending = AyuGramSending.storeKey
let personal = "swiftgram.ayuGram.personalization.v1"
let metadata = "ayugram-plugins/sample/kv.json"
let protectedKeys = ["ayugram.links.check", "ayugram.links.scriptAllowed", "ayugram.hiddenchats.v1",
                     "swiftgram.ayuGram.privacy.v1", "swiftgram.ayuGram.ghostExceptions.v1",
                     "ayugram.style.samples", "ayuGram.pushRelay.keys", "ayugram.futurePreference",
                     "primaryUserId", "messageFilterKeywords", "outgoingLanguageTranslation", "showTabNamesExceptions"]
for key in protectedKeys { testDefaults.set("device", forKey: key) }
group.set(true, forKey: "legacyNotificationsFix")
group.set(true, forKey: "hideAccountInNotifications")
group.set(true, forKey: "showTabNames")
testDefaults.set(false, forKey: "showTabNames")
testDefaults.set("2", forKey: "chatListLines")
testDefaults.set(Data(#"{"profileV2":false,"profileNowPlaying":true,"disableLinkWarning":true}"#.utf8), forKey: extra)
testDefaults.set(Data(#"{"tidySpaces":true,"previewSample":"sample","hyperlinkTitles":{"1":"fixture"}}"#.utf8), forKey: sending)
testDefaults.set(Data(#"{"customFontFile":"custom-Test.ttf","appBadgeImageFile":"appbadge-Test.png"}"#.utf8), forKey: personal)
let files = ["AyuGramAppearance/sample.jpg", "AyuFonts/custom-Test.ttf", "AyuFonts/appbadge-Test.png",
             "AyuBadges/badge-1/badge.json", "AyuBadges/badge-1/assets/p-1.png", "AyuCustomIcon/photo.jpg",
             "AyuRoundDesign/img-current.png"]
let marker = Data("fixture".utf8)
for path in files + [metadata, "AyuRoundDesign/img-old.png", "AyuFonts/Bundled/system.ttf"] {
    try writeFixture(path, marker)
}
try writeFixture("AyuRoundDesign/design.json", Data(#"{"overlays":[{"kind":0,"imageFile":"img-current.png"}]}"#.utf8))
let linked = support.appendingPathComponent("AyuFonts/custom-linked.ttf")
try manager.createSymbolicLink(at: linked, withDestinationURL: support.appendingPathComponent("AyuFonts/custom-Test.ttf"))
precondition(AyuGramPersonalization.shared.customFontURL?.lastPathComponent == "custom-Test.ttf")
precondition(AyuGramPersonalization.shared.appBadgeImageURL?.lastPathComponent == "appbadge-Test.png")
precondition(!AyuGramPersonalization.isValidAsset("custom-Test/catalog.ttf", badge: false))

let (plainURL, plainSummary) = try Backup.export(includeFiles: false, build: "1.0 (1)")
let (fullURL, fullSummary) = try Backup.export(includeFiles: true, build: "1.0 (1)")
let plain = try Backup.read(plainURL)
let full = try Backup.read(fullURL)
precondition(plainSummary.files == 0 && (plain["files"] as! [String: Data]).isEmpty)
precondition(fullSummary.files == files.count + 1 && fullSummary.skippedFiles == 0,
             "Backup file counts: expected \(files.count + 1), exported \(fullSummary.files), skipped \(fullSummary.skippedFiles)")
precondition(Set((full["files"] as! [String: Data]).keys) == Set(files + ["AyuRoundDesign/design.json"]))
for payload in [plain, full] {
    let standard = payload["standard"] as! [String: Any]
    precondition(Set(standard.keys) == Set(["showTabNames", "chatListLines", extra, sending, personal]))
    precondition((payload["group"] as! [String: Bool]) == ["legacyNotificationsFix": true])
    let publicExtra = try JSONDecoder().decode([String: Bool].self, from: standard[extra] as! Data)
    let publicSending = try JSONDecoder().decode([String: Bool].self, from: standard[sending] as! Data)
    precondition(publicExtra == ["profileV2": false] && publicSending == ["tidySpaces": true])
}

var old = full
var imported = full["standard"] as! [String: Any]
for key in protectedKeys { imported[key] = "other" }
imported[extra] = testDefaults.data(forKey: extra)
imported[sending] = testDefaults.data(forKey: sending)
imported["stickerSize"] = "wrong type"
old["standard"] = imported
old["group"] = ["legacyNotificationsFix": false, "hideAccountInNotifications": false]
old["files"] = [metadata: Data("old".utf8), "AyuGramAppearance/second.jpg": marker, "AyuFonts/Bundled/system.ttf": marker]
let legacy = try Backup.read(archive(old))
testDefaults.set(true, forKey: "showTabNames")
testDefaults.set(Data(#"{"profileV2":true,"profileNowPlaying":false,"disableLinkWarning":false}"#.utf8), forKey: extra)
testDefaults.set(Data(#"{"tidySpaces":false,"previewSample":"device","hyperlinkTargets":{"1":9007199254740993}}"#.utf8), forKey: sending)
let preview = Backup.describe(legacy)
let applied = Backup.apply(legacy)
precondition(preview.settings == 6 && preview.files == 1 && preview.skippedFiles == 2)
precondition(applied.settings == preview.settings && applied.files == preview.files && applied.skippedFiles == preview.skippedFiles)
precondition(!testDefaults.bool(forKey: "showTabNames") && !group.bool(forKey: "legacyNotificationsFix"))
precondition(group.bool(forKey: "hideAccountInNotifications"))
for key in protectedKeys { precondition(testDefaults.string(forKey: key) == "device") }
let after = try JSONDecoder().decode([String: Bool].self, from: testDefaults.data(forKey: extra)!)
precondition(after == ["profileV2": false, "profileNowPlaying": false, "disableLinkWarning": false])
precondition(AyuGramSending.settings.tidySpaces && AyuGramSending.settings.previewSample == "device")
precondition(AyuGramSending.settings.hyperlinkTargets == ["1": 9007199254740993])
let preserved = try Data(contentsOf: support.appendingPathComponent(metadata))
precondition(preserved == marker && manager.fileExists(atPath: support.appendingPathComponent("AyuGramAppearance/second.jpg").path))
let linkedResult = Backup.apply(["files": ["AyuFonts/custom-linked.ttf": marker]])
precondition(linkedResult.files == 0 && linkedResult.skippedFiles == 1)
let mixed = Backup.describe(["files": ["AyuGramAppearance/sample.jpg": marker, "AyuFonts/custom-Test.ttf": "missing",
                                        "AyuRoundDesign/img-old.png": marker] as [String: Any]])
precondition(mixed.files == 1 && mixed.skippedFiles == 2)
let outOfRange = Backup.describe(["standard": ["stickerSize": UInt32.max, "ayugram.adaptiveIcons.accent": UInt32.max]])
precondition(outOfRange.settings == 1)
let restored = Backup.apply(full)
precondition(restored.files == fullSummary.files && restored.settings == fullSummary.settings && restored.skippedFiles == 0)
let oversized = sandbox.appendingPathComponent("size-check")
try Data().write(to: oversized)
let handle = try FileHandle(forWritingTo: oversized)
try handle.truncate(atOffset: 259 * 1024 * 1024)
try handle.close()
do { _ = try Backup.read(oversized); preconditionFailure() } catch AyuGramSettingsBackupError.unreadable {}
do { _ = try Backup.read(archive(["format": "ayugram.settings"])); preconditionFailure() } catch AyuGramSettingsBackupError.wrongFormat {}
do { _ = try Backup.read(archive(["format": "ayugram.settings", "version": 1, "files": []])); preconditionFailure() } catch AyuGramSettingsBackupError.wrongFormat {}
do { _ = try Backup.read(archive(["format": "ayugram.settings", "version": 2])); preconditionFailure() } catch AyuGramSettingsBackupError.newerVersion {}
print("AyuGram backup: settings-only, media, private fields, legacy restore, file limits and linked assets passed")
