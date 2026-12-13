import Foundation
import CoreFoundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct AyuGramUpdateInfo: Equatable {
    public let build: Int
    public let version: String
    public let url: String
    /// Direct IPA links by variant ("standard", "custom"), used to install the update.
    public fileprivate(set) var ipa: [String: String] = [:]
}

/// Checks the published update manifest. Only the manifest is downloaded; nothing
/// about the user or the device is sent. The manifest also carries the block list.
public final class AyuGramUpdates {
    public enum CheckResult: Equatable {
        case available(AyuGramUpdateInfo)
        case current
        case failed
    }

    public static let shared = AyuGramUpdates()
    public static let didChange = Notification.Name("AyuGram.Updates.didChange")
    public static let manifestURL = URL(string: "https://raw.githubusercontent.com/mapix3/AyuGram-iOS/standard/update.json")!
    public static let channelURL = "https://t.me/ayugramiosupdates"
    public static let developerId: Int64 = 1272887902
    /// Id of the chat list notice that announces an update.
    public static let noticeId = "ayugram-update"
    /// Shows the update dialog; installed by the settings module once the app is ready.
    public static var presentUpdate: (() -> Void)?
    public static var manifestObserver: ((Data) -> Void)?

    private let lock = NSLock()
    private var available: AyuGramUpdateInfo?
    private let ignoredKey = "ayugram.updates.ignoredBuild"

    public init() {}

    public var availableUpdate: AyuGramUpdateInfo? {
        lock.lock(); defer { lock.unlock() }
        return available
    }

    public var currentBuild: Int {
        return Int((Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "") ?? 0
    }

    public func isIgnored(_ info: AyuGramUpdateInfo) -> Bool {
        return UserDefaults.standard.integer(forKey: ignoredKey) >= info.build
    }

    public func ignore(_ info: AyuGramUpdateInfo) {
        UserDefaults.standard.set(info.build, forKey: ignoredKey)
        NotificationCenter.default.post(name: Self.didChange, object: self)
    }

    private static let customPostKey = "ayugram.updates.customPost"

    public static func customPost(completion: @escaping (String) -> Void) {
        let cached = channelLink(UserDefaults.standard.string(forKey: customPostKey))
        var request = URLRequest(url: Self.manifestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        request.httpMethod = "GET"
        let session = URLSession(configuration: .ephemeral)
        session.dataTask(with: request, completionHandler: { data, response, error in
            session.finishTasksAndInvalidate()
            var result = cached ?? Self.channelURL
            if let data = Self.manifestData(data, response: response, error: error),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let post = Self.channelLink(object["customPost"] as? String) {
                UserDefaults.standard.set(post, forKey: customPostKey)
                result = post
            }
            DispatchQueue.main.async { [result] in
                completion(result)
            }
        }).resume()
    }

    public static func parse(_ data: Data, currentBuild: Int) -> AyuGramUpdateInfo? {
        guard case let .available(info) = result(data: data, statusCode: 200, currentBuild: currentBuild) else { return nil }
        return info
    }

    static func manifestData(_ data: Data?, response: URLResponse?, error: Error?) -> Data? {
        guard error == nil, let response = response as? HTTPURLResponse,
              response.url?.absoluteString == manifestURL.absoluteString, response.statusCode == 200,
              let data, !data.isEmpty, data.count <= 16384 else { return nil }
        return data
    }

    static func channelLink(_ text: String?) -> String? {
        guard let text else { return nil }
        if text == channelURL || text == channelURL + "/" { return channelURL }
        let prefix = channelURL + "/"
        guard text.hasPrefix(prefix) else { return nil }
        let suffix = text.dropFirst(prefix.count)
        guard let post = Int64(suffix), post > 0, String(post) == suffix else { return nil }
        return text
    }

    private static func releaseLinks(_ links: [String: String], build: Int) -> [String: String] {
        let base = "https://github.com/mapix3/AyuGram-iOS/releases/download/build-\(build)/"
        let custom = base + "AyuGram-custom-\(build).ipa"
        let standard = base + "AyuGram-standard-\(build).ipa"
        var result: [String: String] = [:]
        if links["custom"] == custom { result["custom"] = custom }
        if let value = links["standard"], value == standard || value == custom {
            result["standard"] = value
        }
        return result
    }

    static func result(data: Data?, statusCode: Int?, currentBuild: Int) -> CheckResult {
        guard statusCode == 200, let data, data.count <= 16384,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let url = channelLink(object["url"] as? String) else { return .failed }
        let build: Int
        if let number = object["build"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), let value = number as? Int {
            build = value
        } else if let text = object["build"] as? String, let value = Int(text) {
            build = value
        } else {
            return .failed
        }
        guard build > 0 else { return .failed }
        guard build > currentBuild else { return .current }
        let version = (object["version"] as? String) ?? String(build)
        var info = AyuGramUpdateInfo(build: build, version: version, url: url)
        if let ipa = object["ipa"] as? [String: String] {
            info.ipa = releaseLinks(ipa, build: build)
        }
        return .available(info)
    }

    func apply(_ result: CheckResult) {
        let info: AyuGramUpdateInfo?
        switch result {
        case .failed: return
        case .current: info = nil
        case let .available(value): info = value
        }
        self.lock.lock()
        let changed = self.available != info
        self.available = info
        self.lock.unlock()
        if changed {
            NotificationCenter.default.post(name: Self.didChange, object: self)
        }
    }

    public func check(completion: @escaping (AyuGramUpdateInfo?) -> Void) {
        self.checkResult { result in
            if case let .available(info) = result {
                completion(info)
            } else {
                completion(nil)
            }
        }
    }

    public func checkResult(completion: @escaping (CheckResult) -> Void) {
        var request = URLRequest(url: Self.manifestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpMethod = "GET"
        let session = URLSession(configuration: .ephemeral)
        let current = currentBuild
        session.dataTask(with: request) { [weak self] data, response, error in
            let data = Self.manifestData(data, response: response, error: error)
            let result = Self.result(data: data, statusCode: 200, currentBuild: current)
            if result != .failed, let data {
                Self.manifestObserver?(data)
            }
            session.finishTasksAndInvalidate()
            DispatchQueue.main.async { [weak self] in
                self?.apply(result)
                completion(result)
            }
        }.resume()
    }
}
