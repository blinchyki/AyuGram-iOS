import os
import subprocess
import tempfile
from pathlib import Path

suite = Path(__file__).resolve().parent
root = suite.parents[1]
settings = root / "Swiftgram" / "SGSimpleSettings" / "Sources"
relay = (settings / "AyuGramProfileRelay.swift").read_text()
designer = (settings / "AyuGramProfileDesigner.swift").read_text()
publisher = (root / "submodules/TelegramUI/Sources/AyuGramNowPlayingPublisher.swift").read_text()
avatar = (suite.parent / "AyuAvatarBlurRegression" / "AvatarBlur.swift").read_text()


def section(source, start, end):
    first = source.index(start)
    return source[first:source.index(end, first)]


code = "\n".join([
    "import Foundation",
    "import CoreFoundation",
    section(relay, "public struct AyuGramProfileNftColors", "public final class AyuGramProfileRelay"),
    (suite / "Fixtures.swift").read_text(),
    "extension AyuGramProfileRelay {",
    section(relay, "    static func mediaFileName(", "    public var activeAccount:"),
    section(relay, "    public func entry(rawId:", "    public func observe(rawId:"),
    section(relay, "    private func finish(ids:", "    private func notify(_ ids:"),
    section(relay, "    public func localListMedia(", "    private func cachedMedia("),
    section(relay, "    public func setPreview(", "    public static func makePreviewURL("),
    "}",
    designer,
    section(publisher, "final class AyuGramNowPlayingPublisher", "    private var disposable:"),
    section(publisher, "    private var accountId:", "    private var covers:"),
    "    private var coverCallback: ((String?) -> Void)?",
    section(publisher, "    private func cancelPending()", "    private func resolveCover("),
    "    private func resolveCover(track: Track, completion: @escaping (String?) -> Void) { coverCallback = completion }",
    "}",
    avatar.replace("@main\n", ""),
    (suite / "Profile.swift").read_text(),
])

with tempfile.TemporaryDirectory(prefix="ayu-profile-") as work:
    source = Path(work) / "main.swift"
    source.write_text(code)
    subprocess.run([os.environ.get("SWIFT", "swift"), "-module-cache-path",
                    str(Path(work) / "modules"), str(source)], check=True)
