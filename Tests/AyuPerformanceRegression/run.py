import os
from pathlib import Path
import subprocess
import tempfile

suite = Path(__file__).resolve().parent
root = suite.parents[1]
display = root / "submodules/Display/Source"
effects = (display / "AyuGramEffectsView.swift").read_text()
fonts = (display / "AyuGramFont.swift").read_text()
music = (root / "Swiftgram/AyuSpotify/Sources/AyuSpotify.swift").read_text()
appearance = (root / "Swiftgram/SGSimpleSettings/Sources/AyuGramAppearance.swift").read_text()


def section(text, start, end):
    first = text.index(start)
    return text[first:text.index(end, first)]


code = "\n".join([
    appearance.replace("JSONDecoder()", "CountingDecoder()"),
    section(effects, "private struct AyuGramFlake {", "private struct AyuGramIcicle"),
    section(effects, "private struct AyuGramSurface {", "private final class AyuGramWeakView"),
    (suite / "Fixtures.swift").read_text(),
    "extension FontFixture {",
    section(fonts, "    private static let fontCache:", "    private static let weightLadder:"),
    "}",
    "extension AyuSpotify {",
    section(music, "    private func applicationDidBecomeActive()", "    public var isConfigured:"),
    section(music, "    public func startAppleMusic()", "    public func appleMusicLivePosition()"),
    section(music, "    private func stopAppleMusicTimer()", "    private func refreshAppleMusic()"),
    "}",
    "extension AyuGramEffectsView {",
    section(effects, "    private static func flakeCount(", "    private static func images("),
    section(effects, "    private func rebuildFlakes(", "    fileprivate func step("),
    section(effects, "    private func displaySurfaces(", "    private func fadePiles("),
    "    func frame(dt: CGFloat, size: CGSize, landed: Bool = false) { time += dt",
    section(effects, "        let direction = self.particleDirection", "            var landed = false"),
    "            _ = previousY",
    section(effects, "            if landed ||", "        if self.showsPiles {"),
    "    }",
    "}",
    (suite / "Performance.swift").read_text(),
])

with tempfile.TemporaryDirectory(prefix="ayu-performance-") as work:
    swift = Path(work) / "main.swift"
    swift.write_text(code)
    subprocess.run([os.environ.get("SWIFT", "swift"), "-swift-version", "5", "-warnings-as-errors",
                    "-module-cache-path", str(Path(work) / "modules"), str(swift)],
                   check=True, env={**os.environ, "HOME": work, "XDG_CONFIG_HOME": work, "TMPDIR": work})
