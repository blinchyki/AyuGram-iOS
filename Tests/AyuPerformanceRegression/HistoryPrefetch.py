import os
from pathlib import Path
import subprocess
import tempfile


root = Path(__file__).resolve().parents[2] / "submodules"
source = (root / "TelegramUI/Sources/PrefetchManager.swift").read_text()
core = (root / "TelegramCore/Sources/State/ChatHistoryPreloadManager.swift").read_text()
battery = (root / "TelegramPresentationData/Sources/PresentationData.swift").read_text()


def section(text, start, end):
    first = text.index(start)
    return text[first:text.index(end, first)]


def kit(name):
    return (root / "SSignalKit/SwiftSignalKit/Source" / (name + ".swift")).read_text()


code = "\n".join([
    kit("Atomic"), kit("Disposable"), kit("Subscriber"),
    kit("Signal").split("@available")[0], kit("Signal_Mapping"),
    kit("Signal_Meta").split("public func ignoreValues")[0],
    kit("Signal_Combine").split("public func combineLatest<T1, T2, T3, T4, T5, T6, E>")[0],
    kit("Signal_Dispatch").split("public func deliverOn<T, E>(_ threadPool")[0],
    section(kit("Signal_Dispatch"), "public func runOn<T, E>(_ queue", "public func runOn<T, E>(_ threadPool"),
    """
public struct Queue {
    static func mainQueue() -> Self { Self() }
    func isCurrent() -> Bool { true }
    func async(_ f: () -> Void) { f() }
}
enum UIDevice {
    static let batteryLevelDidChangeNotification = Notification.Name("battery")
    static var current = Battery()
    struct Battery { var batteryLevel: Float = 0.5 }
}
enum AyuGramPower {
    static var lowPowerAsHeat = true
    static var thermalAdaptive = true
    static let didChange = Notification.Name("setting")
}
class DeviceState {
    enum Heat: CaseIterable { case nominal, fair, serious, critical }
    static let thermalStateDidChangeNotification = Notification.Name("thermal")
    static let powerChanged = Notification.Name("power")
    static let processInfo = DeviceState()
    var thermalState = Heat.nominal
    var isLowPowerModeEnabled = false
}
public struct MediaAutoDownloadSettings {
    var energyUsageSettings: Energy
    struct Energy { var activationThreshold: Int32; var autodownloadInBackground: Bool }
}
""",
    section(battery, "public func batteryPercentage(", "private func serviceColor("),
    section(source, "private func historyPrefetchPowerLimited()", "private final class PrefetchMediaContext")
        .replace("ProcessInfo.", "DeviceState.").replace("Notification.Name.NSProcessInfoPowerStateDidChange", "DeviceState.powerChanged"),
    """
var settingsSink: Subscriber<MediaAutoDownloadSettings, NoError>!
var leanSink: Subscriber<Bool, NoError>!
func ayuGramBackgroundLeanSignal() -> Signal<Bool, NoError> {
    return Signal { leanSink = $0; $0.putNext(false); return EmptyDisposable }
}
enum sharedContext {
    static let automaticMediaDownloadSettings = Signal<MediaAutoDownloadSettings, NoError> {
        settingsSink = $0; return EmptyDisposable
    }
}
final class History {
    let queue = Queue.mainQueue()
    var listDisposable: Disposable?
    var calls = 0
    var active: [Int] = []
    struct Item { var id: Int; var isPriority: Bool; var preloadIndex: Self { self } }
    init() {
        let networkType = Signal<Int, NoError>.single(1)
        let orderedPreloadMedia = Signal<[Item], NoError>.single([Item(id: 1, isPriority: false), Item(id: 2, isPriority: true)])
""",
    section(source, "        let preloadSettings = sharedContext", "    deinit {"),
    """
    func updateOrderedPreloadMedia(_ items: [Item], automaticDownloadSettings: MediaAutoDownloadSettings, networkType: Int, allowHistory: Bool) {
        calls += 1
        active = []
        for mediaItem in items {
""",
    section(source, "                    guard allowHistory", "                    guard let id = mediaItem"),
    """
            active.append(mediaItem.id)
        }
    }
}
func post(_ name: Notification.Name) { NotificationCenter.default.post(name: name, object: nil) }
let history = History()
let device = DeviceState.processInfo
let flags = [false, true]
var cases = 0
for enabled in flags {
    for threshold: Int32 in [4, 15, 96] {
        settingsSink.putNext(.init(energyUsageSettings: .init(activationThreshold: threshold, autodownloadInBackground: enabled)))
        for battery: Float in [-1, 0.15, 0.20] {
            UIDevice.current.batteryLevel = battery
            post(UIDevice.batteryLevelDidChangeNotification)
            for adaptive in flags {
                AyuGramPower.thermalAdaptive = adaptive
                for simulate in flags {
                    AyuGramPower.lowPowerAsHeat = simulate
                    post(AyuGramPower.didChange)
                    for low in flags {
                        device.isLowPowerModeEnabled = low
                        post(DeviceState.powerChanged)
                        for heat in DeviceState.Heat.allCases {
                            device.thermalState = heat
                            post(DeviceState.thermalStateDidChangeNotification)
                            let saving = threshold == 96 || (threshold == 15 && battery == 0.15)
                            let restricted = adaptive && ((simulate && low) || [.serious, .critical].contains(heat))
                            let expected = enabled && !saving && !restricted ? [1, 2] : [2]
                            precondition(history.active == expected)
                            let calls = history.calls
                            post(DeviceState.thermalStateDidChangeNotification)
                            precondition(history.calls == calls)
                            leanSink.putNext(true)
                            precondition(history.active.isEmpty)
                            leanSink.putNext(false)
                            precondition(history.active == expected)
                            cases += 1
                        }
                    }
                }
            }
        }
    }
}
history.listDisposable?.dispose()
let calls = history.calls
device.thermalState = .nominal
device.isLowPowerModeEnabled = false
post(DeviceState.thermalStateDidChangeNotification)
leanSink.putNext(true)
precondition(history.calls == calls)
typealias ChatHistoryPreloadEntity = Int
final class View {
    var media = [1]
    var index = 0
    var isPriority = false
    var isMuted = false
    var hasUnread = false
    var currentHole: Int? { nil }
}
struct Index { let entity: Int; let index = 0 }
final class Preload {
    var views = [1: View(), 2: View(), 3: View()]
    var publications: [[Int]] = []
    func updateMedia() { publications.append(views.filter { !$0.value.media.isEmpty }.keys.sorted()) }
    func update(from: Int?, to: Int?) { preconditionFailure() }
    func change(_ validEntityIds: Set<Int>, priority: Bool) {
""",
    section(core, "            var refreshMedia = false", "            var combinedIndices:"),
    "let combinedIndices = validEntityIds.map { (Index(entity: $0), false, false, priority) }",
    section(core, "            for (index, hasUnread, isMuted, isPriority) in combinedIndices", "                } else {\n                    var threadId:"),
    "                }\n            }",
    section(core, "            if refreshMedia {", "        }\n    }\n    \n    private func updateMedia()"),
    """
    }
}
let preload = Preload()
preload.views[3]?.media = []
preload.change([1, 2], priority: false)
precondition(preload.publications.isEmpty)
preload.change([1, 2], priority: true)
precondition(preload.views.values.allSatisfy { $0.isPriority })
preload.change([1, 2], priority: false)
precondition(preload.views.values.allSatisfy { !$0.isPriority })
preload.change([], priority: false)
preload.change([], priority: false)
precondition(preload.publications == [[1, 2], [1, 2], []])
print("History prefetch: \\(cases) power combinations, priority, view removal and observer lifetimes passed")
""",
])

with tempfile.TemporaryDirectory(prefix="history-prefetch-") as work:
    swift = Path(work) / "main.swift"
    swift.write_text(code)
    subprocess.run([os.environ.get("SWIFT", "swift"), "-swift-version", "5",
                    "-module-cache-path", str(Path(work) / "modules"), swift], check=True, timeout=120)
