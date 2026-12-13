import os
from pathlib import Path
import subprocess
import tempfile

suite = Path(__file__).resolve().parent
root = suite.parents[1]
appearance = root / "Swiftgram/SGSimpleSettings/Sources/AyuGramAppearance.swift"
dial = (root / "Swiftgram/SGSettingsUI/Sources/AyuGramParticleDirectionItem.swift").read_text()
geometry = dial[dial.index("private enum AyuGramDialGeometry"):dial.index("private final class AyuGramParticleDial")]
with tempfile.TemporaryDirectory(prefix="ayu-particle-dial-") as work:
    path = Path(work) / "main.swift"
    path.write_text("\n".join([appearance.read_text(), geometry, (suite / "Dial.swift").read_text()]))
    subprocess.run([os.environ.get("SWIFT", "swift"), "-swift-version", "5", "-warnings-as-errors",
                    "-module-cache-path", str(Path(work) / "modules"), str(path)], check=True,
                   env={**os.environ, "HOME": work, "XDG_CONFIG_HOME": work, "TMPDIR": work})
