import Foundation

struct AyuCustomIconState: Codable, Equatable {
    var zoom: CGFloat = 1.0
    var offsetX: CGFloat = 0.0
    var offsetY: CGFloat = 0.0
    var fill: Int = 0
    var mark: Bool = false
    var label: String = "AyuGram"
    var photoId: UUID?
}

struct AyuCustomIconStorage {
    static let shared = AyuCustomIconStorage(directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("AyuCustomIcon", isDirectory: true))
    let directory: URL

    private var stateURL: URL {
        return self.directory.appendingPathComponent("state.json")
    }

    private func photoURL(_ state: AyuCustomIconState) -> URL {
        return self.directory.appendingPathComponent((state.photoId?.uuidString ?? "photo") + ".jpg")
    }

    func load() -> (Data?, AyuCustomIconState) {
        let state = (try? Data(contentsOf: self.stateURL)).flatMap { try? JSONDecoder().decode(AyuCustomIconState.self, from: $0) } ?? AyuCustomIconState()
        return (try? Data(contentsOf: self.photoURL(state)), state)
    }

    func save(image: Data?, state: AyuCustomIconState) throws -> AyuCustomIconState {
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        var next = state
        if image != nil {
            next.photoId = UUID()
        }
        let encoded = try JSONEncoder().encode(next)
        if let image {
            try image.write(to: self.photoURL(next), options: .atomic)
        }
        do {
            try encoded.write(to: self.stateURL, options: .atomic)
        } catch {
            if image != nil {
                try? FileManager.default.removeItem(at: self.photoURL(next))
            }
            throw error
        }
        if image != nil {
            try? FileManager.default.removeItem(at: self.photoURL(state))
        }
        return next
    }
}
