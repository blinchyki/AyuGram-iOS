import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main
enum AyuGramPluginPolicyTests {
    static func main() {
        let ui = AyuGramPluginPolicy(permissions: ["ui.inject"], domains: ["*"], allowHTTP: false)
        let reader = AyuGramPluginPolicy(permissions: ["messages.read", "account.basic", "ui.inject"], domains: [], allowHTTP: false)
        let network = AyuGramPluginPolicy(permissions: ["network.client"], domains: ["api.example.test", "*.docs.example.test"], allowHTTP: true)
        let https = AyuGramPluginPolicy(permissions: ["network.client"], domains: ["api.example.test"], allowHTTP: false)
        let context = ["dialog": 42]
        precondition(ui.hostInfo(language: "en", myId: 9)["me"] == nil)
        precondition(reader.hostInfo(language: "en", myId: 9)["me"] as? Int64 == 9)
        precondition(ui.menuContext(context)?.isEmpty == true)
        precondition(reader.menuContext(context)?["dialog"] as? Int == 42)
        precondition(network.menuContext(context) == nil)
        for name in ["*", "message.received", "chat.opened", "chat.*"] {
            precondition(!ui.mayReceive(name) && reader.mayReceive(name))
        }
        precondition(ui.mayReceive("app.start"))
        let origin = URL(string: "https://api.example.test/index")!
        let http = URL(string: "http://api.example.test/index")!
        let docs = URL(string: "https://help.docs.example.test/topics")!
        let other = URL(string: "https://other.example.test/index")!
        precondition(!ui.permits(origin) && https.permits(origin) && !https.permits(http))
        precondition(network.permits(http) && network.permits(docs) && !network.permits(other))
        precondition(AyuGramPluginPolicy.permitsHeader("X-Format", value: "JSON"))
        precondition(!AyuGramPluginPolicy.permitsHeader("Host", value: "api.example.test"))
        var request = URLRequest(url: origin)
        request.setValue("JSON", forHTTPHeaderField: "X-Format")
        precondition(network.redirect(from: origin, to: request)?.value(forHTTPHeaderField: "X-Format") == "JSON")
        request.url = docs
        precondition(network.redirect(from: origin, to: request)?.url == docs)
        precondition(network.redirect(from: origin, to: request)?.value(forHTTPHeaderField: "X-Format") == nil)
        request.httpMethod = "POST"
        precondition(network.redirect(from: origin, to: request) == nil)
        precondition(network.redirect(from: origin, to: URLRequest(url: other)) == nil)
        precondition(network.redirect(from: origin, to: URLRequest(url: http)) == nil)
        let session = AyuGramPluginTransport.session(policy: network)
        defer { session.invalidateAndCancel() }
        precondition(session.configuration.urlCredentialStorage == nil)
        precondition(session.configuration.httpCookieStorage == nil)
        precondition(!session.configuration.httpShouldSetCookies)
        print("Plugin event, account, menu and network policies passed")
    }
}
