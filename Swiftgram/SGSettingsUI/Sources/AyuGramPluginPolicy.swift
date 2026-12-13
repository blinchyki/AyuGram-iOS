import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct AyuGramPluginPolicy {
    let permissions: Set<String>
    let domains: [String]
    let allowHTTP: Bool

    func mayReceive(_ name: String) -> Bool {
        if name == "*" || name.hasPrefix("message.") || name.hasPrefix("chat.") {
            return self.permissions.contains("messages.read")
        }
        return true
    }

    func hostInfo(language: String, myId: Int64) -> [String: Any] {
        var result: [String: Any] = ["language": language, "platform": "ios", "version": "1.0"]
        if self.permissions.contains("account.basic") {
            result["me"] = myId
        }
        return result
    }

    func menuContext(_ payload: [String: Any]) -> [String: Any]? {
        guard self.permissions.contains("ui.inject") else { return nil }
        return self.permissions.contains("messages.read") ? payload : [:]
    }

    func permits(_ url: URL) -> Bool {
        guard self.permissions.contains("network.client"), url.user == nil, url.password == nil,
              let scheme = url.scheme?.lowercased(), scheme == "https" || (self.allowHTTP && scheme == "http"),
              let host = url.host?.lowercased(), !host.isEmpty else { return false }
        return self.domains.contains { domain in
            let rule = domain.lowercased()
            if rule == "*" { return true }
            if rule.hasPrefix("*.") {
                let base = String(rule.dropFirst(2))
                return !base.isEmpty && (host == base || host.hasSuffix("." + base))
            }
            return host == rule
        }
    }

    static func permitsHeader(_ key: String, value: String) -> Bool {
        let reserved = ["host", "content-length", "connection", "transfer-encoding", "proxy-authorization", "proxy-connection"]
        return !key.isEmpty && !reserved.contains(key.lowercased()) && key.utf8.allSatisfy {
            (48...57).contains($0) || (65...90).contains($0) || (97...122).contains($0) || "!#$%&'*+-.^_`|~".utf8.contains($0)
        } && !value.unicodeScalars.contains { CharacterSet.newlines.contains($0) || $0.value == 0 }
    }

    func redirect(from source: URL, to request: URLRequest) -> URLRequest? {
        guard self.permits(source), let target = request.url, self.permits(target),
              source.scheme?.lowercased() != "https" || target.scheme?.lowercased() == "https" else { return nil }
        if source.host?.lowercased() == target.host?.lowercased(), source.port == target.port, source.scheme?.lowercased() == target.scheme?.lowercased() {
            return request
        }
        guard ["GET", "HEAD"].contains(request.httpMethod ?? "GET"), request.httpBody == nil, request.httpBodyStream == nil else { return nil }
        var clean = URLRequest(url: target, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: request.timeoutInterval)
        clean.httpMethod = request.httpMethod
        return clean
    }
}

final class AyuGramPluginTransport: NSObject, URLSessionTaskDelegate {
    private let policy: AyuGramPluginPolicy

    init(policy: AyuGramPluginPolicy) {
        self.policy = policy
        super.init()
    }

    static func session(policy: AyuGramPluginPolicy) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration, delegate: AyuGramPluginTransport(policy: policy), delegateQueue: nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(response.url.flatMap { self.policy.redirect(from: $0, to: request) })
    }
}
