import Foundation

public enum AyuGramSessionLog {
    private static let queue = DispatchQueue(label: "AyuGramSessionLog")
    private static let maxSize = 256 * 1024

    private static var path: String? {
        guard !Bundle.main.bundlePath.hasSuffix(".appex"), let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else {
            return nil
        }
        return library.appendingPathComponent("ayu-session.log").path
    }

    public static func lastAuthError() -> String {
        return UserDefaults.standard.string(forKey: "ayu.lastAuthError") ?? "-"
    }

    public static func log(_ text: String) {
        let event = AyuGramSessionDiagnostics.event(text)
        Logger.shared.log("AyuSession", event)
        guard let path = self.path else {
            return
        }
        let version = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "?"
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) [\(version)] \(event)\n"
        self.queue.async {
            guard let data = line.data(using: .utf8) else {
                return
            }
            var current = (try? Data(contentsOf: URL(fileURLWithPath: path))) ?? Data()
            current.append(data)
            if current.count > self.maxSize {
                current = current.suffix(self.maxSize / 2)
            }
            try? current.write(to: URL(fileURLWithPath: path), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    public static var hasDiagnostics: Bool {
        return !self.diagnosticReports().isEmpty
    }

    private static func diagnosticReports() -> [URL] {
        guard let path = self.path else { return [] }
        return AyuGramSessionDiagnostics.reports(in: URL(fileURLWithPath: path).deletingLastPathComponent().appendingPathComponent("ayu-diagnostics", isDirectory: true))
    }

    public static func prepareShare(includeDiagnostics: Bool, completion: @escaping (URL?, [URL]) -> Void) {
        self.queue.async {
            var result: URL?
            if let path = self.path, let data = FileManager.default.contents(atPath: path) {
                result = try? AyuGramSessionDiagnostics.saveSnapshot(String(decoding: data, as: UTF8.self), in: FileManager.default.temporaryDirectory)
            }
            let snapshot = result
            let reports = includeDiagnostics ? self.diagnosticReports() : []
            DispatchQueue.main.async {
                completion(snapshot, reports)
            }
        }
    }
}
