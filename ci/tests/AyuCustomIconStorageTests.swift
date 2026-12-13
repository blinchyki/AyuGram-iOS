import Foundation

@main
enum AyuCustomIconStorageTests {
    static func main() throws {
        let manager = FileManager.default
        let directory = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: directory) }
        let store = AyuCustomIconStorage(directory: directory)
        let legacy = directory.appendingPathComponent("photo.jpg")
        let stateFile = directory.appendingPathComponent("state.json")
        let old = Data("old".utf8)
        let next = Data("next".utf8)
        try old.write(to: legacy)
        try Data(#"{"zoom":2,"offsetX":0,"offsetY":0,"fill":1,"mark":true,"label":"Old"}"#.utf8).write(to: stateFile)
        let (photo, loaded) = store.load()
        precondition(photo == old && loaded.label == "Old" && loaded.photoId == nil)
        var draft = loaded
        draft.label = "New"
        let saved = try store.save(image: next, state: draft)
        precondition(saved.photoId != nil && store.load().0 == next && store.load().1 == saved)
        precondition(!manager.fileExists(atPath: legacy.path))
        var edited = saved
        edited.zoom = 1.5
        let retained = try store.save(image: nil, state: edited)
        precondition(retained.photoId == saved.photoId && store.load().0 == next && store.load().1 == edited)
        let backup = directory.appendingPathComponent("backup")
        try manager.moveItem(at: stateFile, to: backup)
        try manager.createDirectory(at: stateFile, withIntermediateDirectories: false)
        try old.write(to: stateFile.appendingPathComponent("block"))
        do {
            _ = try store.save(image: old, state: retained)
            preconditionFailure("A failed state write must not look successful")
        } catch {}
        try manager.removeItem(at: stateFile)
        try manager.moveItem(at: backup, to: stateFile)
        precondition(store.load().0 == next && store.load().1 == retained)
        let photos = try manager.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".jpg") }
        precondition(photos.count == 1)
        print("Custom icon persistence: legacy load, save, reuse and rollback passed")
    }
}
