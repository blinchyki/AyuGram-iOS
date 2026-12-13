import os
import subprocess
import tempfile
from pathlib import Path

suite = Path(__file__).resolve().parent
root = suite.parents[1]
peer = root / "submodules/TelegramUI/Components/PeerInfo"
model = peer / "ProfileModel/Sources"
core = peer / "ProfileScreen/Sources/PageCore"
relay = (root / "Swiftgram/SGSimpleSettings/Sources/AyuGramProfileRelay.swift").read_text()
design = (core / "ProfilePageCore+AyuDesign.swift").read_text()


def section(text, start, end):
    first = text.index(start)
    return text[first:text.index(end, first)]


code = "\n".join([
    "import Foundation",
    "import CoreFoundation",
    "#if canImport(CoreGraphics)\nimport CoreGraphics\n#endif",
    section(relay, "public struct AyuGramProfileLayoutItem", "public struct AyuGramProfileStyle"),
    "enum AyuGramProfileStyle {",
    section(relay[relay.index("public struct AyuGramProfileStyle"):], "    static func clamp(", "    static func color("),
    "}",
    section(design, "struct AyuProfileStickerSource", "    var isEmpty: Bool"), "}",
    "final class ProfilePageCore {}",
    section((model / "ProfileMusicIsland.swift").read_text(), "public enum ProfileMusicIslandMetrics", "public struct ProfileMusicSession"),
    (model / "ProfileHeaderLayout.swift").read_text().replace("import CoreGraphics", ""),
    (core / "AyuProfileCardLayout.swift").read_text().replace("import ProfileModel", "").replace("import SGSimpleSettings", ""),
    (suite / "HeaderLayout.swift").read_text(),
])

with tempfile.TemporaryDirectory(prefix="ayu-header-") as work:
    source = Path(work) / "main.swift"
    source.write_text(code)
    subprocess.run([os.environ.get("SWIFT", "swift"), "-warnings-as-errors",
                    "-module-cache-path", str(Path(work) / "modules"), str(source)], check=True)
