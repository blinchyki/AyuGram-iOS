import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main
struct UpdateManifestTests {
    static func expect(_ value: @autoclosure () -> Bool, _ text: String) { precondition(value(), text) }
    static func data(_ json: String) -> Data { json.data(using: .utf8)! }

    static func main() {
        let newer = AyuGramUpdates.parse(data(#"{"build": 200301, "version": "12.6", "url": "https://t.me/ayugramiosupdates/5"}"#), currentBuild: 200201)
        expect(newer == AyuGramUpdateInfo(build: 200301, version: "12.6", url: "https://t.me/ayugramiosupdates/5"), "A newer build is offered")
        expect(AyuGramUpdates.parse(data(#"{"build": 200201, "url": "https://t.me/ayugramiosupdates"}"#), currentBuild: 200201) == nil, "The same build is not offered")
        expect(AyuGramUpdates.parse(data(#"{"build": 100, "url": "https://t.me/ayugramiosupdates"}"#), currentBuild: 200201) == nil, "An older build is not offered")
        expect(AyuGramUpdates.parse(data(#"{"build": 300000, "url": "http://t.me/x"}"#), currentBuild: 1) == nil, "Only https links are accepted")
        expect(AyuGramUpdates.parse(data(#"{"build": "300000", "url": "https://t.me/ayugramiosupdates"}"#), currentBuild: 1)?.version == "300000", "A string build works and names the version")
        expect(AyuGramUpdates.parse(data("not json"), currentBuild: 1) == nil, "A broken manifest is ignored")
        let base = "https://github.com/mapix3/AyuGram-iOS/releases/download/build-300000/"
        let custom = base + "AyuGram-custom-300000.ipa"
        let standard = base + "AyuGram-standard-300000.ipa"
        func links(_ map: [String: String]) -> [String: String]? {
            let value: [String: Any] = ["build": 300000, "url": AyuGramUpdates.channelURL, "ipa": map]
            let encoded = try! JSONSerialization.data(withJSONObject: value)
            return AyuGramUpdates.parse(encoded, currentBuild: 1)?.ipa
        }
        expect(links(["standard": standard, "custom": custom]) == ["standard": standard, "custom": custom], "Both official variants work")
        expect(links(["standard": custom, "custom": custom]) == ["standard": custom, "custom": custom], "The existing Standard migration works")
        expect(links(["standard": standard, "custom": standard, "extra": custom]) == ["standard": standard], "Unknown and mismatched variants are excluded")
        for link in ["https://example.invalid/app.ipa", base + "AyuGram-custom-300001.ipa", custom + "?download=true", custom + "#release"] {
            expect(links(["custom": link]) == [:], "Unapproved IPA links fall back to the channel")
        }
        for link in ["https://t.me/example", "https://example.invalid", AyuGramUpdates.channelURL + "/0", AyuGramUpdates.channelURL + "/news"] {
            expect(AyuGramUpdates.channelLink(link) == nil, "Only the official channel and numbered posts are allowed")
        }
        let officialPost = AyuGramUpdates.channelURL + "/153"
        expect(AyuGramUpdates.channelLink(officialPost) == officialPost, "The current channel post is supported")
        let latest = data(#"{"build": 300000, "url": "https://t.me/ayugramiosupdates"}"#)
        let validResponse = HTTPURLResponse(url: AyuGramUpdates.manifestURL, statusCode: 200, httpVersion: nil, headerFields: nil)
        let otherResponse = HTTPURLResponse(url: URL(string: "https://example.invalid")!, statusCode: 200, httpVersion: nil, headerFields: nil)
        expect(AyuGramUpdates.manifestData(latest, response: validResponse, error: nil) == latest, "The bundled endpoint is accepted")
        expect(AyuGramUpdates.manifestData(latest, response: otherResponse, error: nil) == nil, "An unexpected response origin is rejected")
        expect(AyuGramUpdates.manifestData(latest, response: validResponse, error: URLError(.timedOut)) == nil, "Incomplete responses are ignored")
        expect(AyuGramUpdates.manifestData(Data(count: 16385), response: validResponse, error: nil) == nil, "Oversized responses are ignored")
        let updates = AyuGramUpdates()
        updates.apply(AyuGramUpdates.result(data: latest, statusCode: 200, currentBuild: 1))
        expect(updates.availableUpdate?.build == 300000, "A verified newer build is cached")
        for result in [
            AyuGramUpdates.result(data: nil, statusCode: nil, currentBuild: 1),
            AyuGramUpdates.result(data: latest, statusCode: 503, currentBuild: 1),
            AyuGramUpdates.result(data: Data(count: 16385), statusCode: 200, currentBuild: 1),
            AyuGramUpdates.result(data: data("broken"), statusCode: 200, currentBuild: 1),
            AyuGramUpdates.result(data: data(#"{"build": true, "url": "https://t.me/ayugramiosupdates"}"#), statusCode: 200, currentBuild: 1),
            AyuGramUpdates.result(data: data(#"{"build": 300000, "url": "https://"}"#), statusCode: 200, currentBuild: 1)
        ] {
            expect(result == .failed, "Transport and manifest failures are not current builds")
            updates.apply(result)
            expect(updates.availableUpdate?.build == 300000, "A failed check preserves the previous offer")
        }
        let current = AyuGramUpdates.result(data: latest, statusCode: 200, currentBuild: 300000)
        expect(current == .current, "Only a valid response can report no update")
        updates.apply(current)
        expect(updates.availableUpdate == nil, "A valid current response clears the old offer")
        print("Update manifest: official origin, channel, build and release variants verified")
    }
}
