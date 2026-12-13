import Foundation

enum AyuGramSessionDiagnostics {
    private static let filename = try? NSRegularExpression(pattern: #"^diagnostics-[0-9]{8}-[0-9]{6}(?:-[0-9]+)?\.json$"#)
    private static let timestamp = try? NSRegularExpression(pattern: #"^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z \[(?:[0-9.]{1,20}|\?)\] )(.+)$"#)
    private static let battery = try? NSRegularExpression(pattern: #"^battery (?:screen|background): [0-9]{1,8} min, -?[0-9]{1,3}% \(-?[0-9]{1,5}[.,][0-9]%/h\), mode (?:audio|location|audioAndLocation|off)(?:, message batches [0-9]{1,8})?(?:, charging)?(?:, low power)?(?:, 60hz cap)?$"#)
    private static let thermal = try? NSRegularExpression(pattern: #"^(?:cpu [0-9]{1,5}%|thermal (?:nominal|fair|serious|critical|unknown)|battery [0-9]{1,3}%|charging|low power|[0-9]{1,5} threads)$"#)

    private static func exact(_ regex: NSRegularExpression?, _ input: String) -> Bool {
        let range = NSRange(input.startIndex..., in: input)
        return regex?.firstMatch(in: input, range: range)?.range == range
    }

    static func event(_ text: String) -> String {
        if text.hasPrefix("battery ") {
            return exact(self.battery, text) ? text : "battery sample"
        }
        if text.hasPrefix("heat: ") {
            if text.hasPrefix("heat: keep-alive paused") {
                return "heat: keep-alive paused"
            }
            if text.contains("protection is off") {
                return "heat: protection is off"
            }
            var label = "heat: "
            var rest = String(text.dropFirst(6))
            for phase in ["screen ", "background "] where rest.hasPrefix(phase) {
                label += phase
                rest.removeFirst(phase.count)
                break
            }
            if let end = rest.range(of: "; ") {
                rest = String(rest[end.upperBound...])
            }
            let fields = rest.components(separatedBy: ", ").filter { self.exact(self.thermal, $0) }
            return label + (fields.isEmpty ? "sample" : fields.joined(separator: ", "))
        }
        if text.hasPrefix("account ") {
            for reason in ["logout signal", "logging out", "has no authorization", "server answered", "check failed"] where text.contains(reason) {
                return "account " + reason
            }
            return "account event"
        }
        if text.hasPrefix("logout account") { return "logout account" }
        if text.hasPrefix("network: authorization required") { return "network: authorization required" }
        if text.hasPrefix("network: logout check") { return "network: logout check" }
        if text.hasPrefix("launch ") { return "launch " + (text.contains("storage=group") ? "storage=group" : "storage=fallback") }
        if text.hasPrefix("delete ") {
            for source in ["confirmation", "history check", "private/group", "channel", "relay"] where text.hasPrefix("delete " + source + ":") {
                let prefix = "delete " + source + ": "
                let allowed = ["saving is off", "not in database", "already kept", "not a cloud message", "empty", "kept", "ids not found in any private chat or group", "messages from chats this account does not know"]
                let outcomes = String(text.dropFirst(prefix.count)).components(separatedBy: ", ").prefix(21).compactMap { part in
                    allowed.first(where: { part == $0 || part.hasSuffix(" " + $0) })
                }
                return prefix + (outcomes.isEmpty ? "event" : outcomes.joined(separator: ", "))
            }
            return "delete event"
        }
        if text.hasPrefix("video: renderer ") {
            return text.hasPrefix("video: renderer failed") ? "video: renderer failed" : "video: renderer interrupted"
        }
        return "event"
    }

    static func snapshot(_ log: String) -> String {
        return log.split(whereSeparator: { $0.isNewline }).compactMap { line -> String? in
            let input = String(line)
            guard let match = self.timestamp?.firstMatch(in: input, range: NSRange(input.startIndex..., in: input)),
                  let prefix = Range(match.range(at: 1), in: input),
                  let body = Range(match.range(at: 2), in: input) else {
                return nil
            }
            return String(input[prefix]) + self.event(String(input[body]))
        }.joined(separator: "\n")
    }

    static func saveSnapshot(_ log: String, in directory: URL) throws -> URL {
        let safe = self.snapshot(log)
        guard !safe.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        let target = directory.appendingPathComponent("ayu-session-\(UUID().uuidString).log")
        try Data((safe + "\n").utf8).write(to: target, options: [.atomic, .completeFileProtection])
        return target
    }

    static func reports(in directory: URL) -> [URL] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey]
        guard let info = try? directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              info.isDirectory == true, info.isSymbolicLink == false,
              let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) else { return [] }
        let reports = files.filter { url in
            guard self.exact(self.filename, url.lastPathComponent),
                  let values = try? url.resourceValues(forKeys: keys) else { return false }
            return values.isRegularFile == true && values.isSymbolicLink == false
        }
        return Array(reports.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }).prefix(12))
    }
}
