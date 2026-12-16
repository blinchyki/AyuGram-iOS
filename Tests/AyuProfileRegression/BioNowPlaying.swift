import Foundation

@main
enum AyuGramBioNowPlayingTests {
    static func main() {
        let template = AyuGramBioNowPlayingConfig.defaultTemplate
        let track = AyuGramBioNowPlayingTrack(title: "Blinding Lights", artist: "The Weeknd")
        precondition(AyuGramBioNowPlayingRender.render(template: template, track: track, limit: 70) == "🎵 The Weeknd — Blinding Lights")
        precondition(AyuGramBioNowPlayingRender.render(template: template, track: track, limit: 25) == "🎵 Blinding Lights")
        let short = AyuGramBioNowPlayingRender.render(template: template, track: track, limit: 10)
        precondition(short == "🎵 Blindi…")
        precondition(AyuGramBioNowPlayingRender.length(short) <= 10)
        let noArtist = AyuGramBioNowPlayingTrack(title: "Intro", artist: "")
        precondition(AyuGramBioNowPlayingRender.render(template: template, track: noArtist, limit: 70) == "🎵 Intro")
        precondition(AyuGramBioNowPlayingRender.withoutArtist("{track} by {artist}") == "{track}")
        precondition(AyuGramBioNowPlayingRender.render(template: "{track}", track: track, limit: 5) == "Blin…")
        let long = AyuGramBioNowPlayingTrack(title: String(repeating: "x", count: 300), artist: String(repeating: "y", count: 300))
        for limit in [1, 2, 3, 70, 140] {
            precondition(AyuGramBioNowPlayingRender.length(AyuGramBioNowPlayingRender.render(template: template, track: long, limit: limit)) <= limit)
        }
        var config = AyuGramBioNowPlayingConfig()
        config.template = "   "
        precondition(config.effectiveTemplate == template)
        let decoded = try? JSONDecoder().decode(AyuGramBioNowPlayingConfig.self, from: Data("{\"enabled\":true}".utf8))
        precondition(decoded?.enabled == true && decoded?.template == template && decoded?.timeoutMinutes == 0)
    }
}
