import Foundation

@main
enum SessionDiagnosticsTests {
    static func main() throws {
        let prefix = "2026-01-01T10:00:00Z [100] "
        let battery = "battery background: 20 min, 2% (6.0%/h), mode audioAndLocation, message batches 3, low power"
        let log = [
            "partial line",
            prefix + "account 12345 logout signal, last auth error: sample error",
            prefix + "network: authorization required, sample error",
            prefix + "delete private/group: user12345:99 kept, group321:100 already kept",
            prefix + "heat: screen cpu 20%, thermal fair, battery 48%, threads sample 12%, 15 threads",
            prefix + battery,
            prefix + "unrecognized sample event"
        ].joined(separator: "\n")
        let expected = [
            "account logout signal",
            "network: authorization required",
            "delete private/group: kept, already kept",
            "heat: screen cpu 20%, thermal fair, battery 48%, 15 threads",
            battery,
            "event"
        ].map { prefix + $0 }.joined(separator: "\n")
        precondition(AyuGramSessionDiagnostics.snapshot(log) == expected)
        precondition(AyuGramSessionDiagnostics.snapshot(expected) == expected)
        precondition(AyuGramSessionDiagnostics.event(battery + ", sample") == "battery sample")
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: base) }
        let file = try AyuGramSessionDiagnostics.saveSnapshot(log, in: base)
        let saved = try String(contentsOf: file, encoding: .utf8)
        precondition(saved == expected + "\n")
        precondition((try? AyuGramSessionDiagnostics.saveSnapshot("", in: base)) == nil)
        let report = base.appendingPathComponent("diagnostics-20260101-100000-2.json")
        for item in [report, base.appendingPathComponent("metrics-20260101-100000.json"), base.appendingPathComponent("diagnostics-note.json")] {
            try Data("{}".utf8).write(to: item)
        }
        try manager.createDirectory(at: base.appendingPathComponent("diagnostics-20260101-100002.json"), withIntermediateDirectories: false)
        try manager.createSymbolicLink(at: base.appendingPathComponent("diagnostics-20260101-100003.json"), withDestinationURL: report)
        precondition(AyuGramSessionDiagnostics.reports(in: base).map(\.lastPathComponent) == [report.lastPathComponent])
        for index in 10 ... 22 {
            try Data("{}".utf8).write(to: base.appendingPathComponent("diagnostics-20260101-1000\(index).json"))
        }
        let reports = AyuGramSessionDiagnostics.reports(in: base)
        precondition(reports.count == 12 && reports.first?.lastPathComponent == "diagnostics-20260101-100022.json")
        print("Session log redaction, snapshots and diagnostic selection passed")
    }
}
