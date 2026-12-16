from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


def check(root):
    settings = root / 'Swiftgram/SGSettingsUI/Sources'
    loudness = root / 'submodules/TelegramUI/Components/Chat/AyuLoudnessBadge/Sources'
    suites = [
        (loudness / 'AyuLoudnessAccumulator.swift', 'Tests/AyuLoudnessRegression/AyuLoudnessRegression.swift'),
        (settings / 'AyuGramPythonMetadata.swift', 'Tests/AyuPythonRegression/Metadata.swift'),
        (settings / 'AyuGramPluginStorage.swift', 'Tests/AyuPythonRegression/Storage.swift'),
        (settings / 'AyuGramPluginPolicy.swift', 'Tests/AyuPythonRegression/Permissions.swift'),
        (settings / 'AyuGramCustomIconStorage.swift', 'ci/tests/AyuCustomIconStorageTests.swift'),
        (root / 'submodules/TelegramCore/Sources/Account/AyuGramSessionDiagnostics.swift', 'Tests/AyuPrivacyRegression/Diagnostics.swift'),
        (root / 'Swiftgram/SGSimpleSettings/Sources/AyuGramBioNowPlaying.swift', 'Tests/AyuProfileRegression/BioNowPlaying.swift'),
    ]
    if sys.platform == 'darwin':
        suites.append((root / 'Swiftgram/SGSimpleSettings/Sources/AyuGramHiddenChats.swift', 'Tests/AyuPrivacyRegression/HiddenChats.swift'))
    compiler = ['xcrun', 'swiftc'] if sys.platform == 'darwin' else ['swiftc']
    with tempfile.TemporaryDirectory() as temp:
        for source, test in suites:
            if sys.platform == 'linux' and not shutil.which('clang'):
                subprocess.run(['swift', '-frontend', '-interpret', '-parse-as-library', '-swift-version', '5',
                                source, root / test], cwd=root, check=True, timeout=180)
                continue
            binary = Path(temp) / source.stem
            subprocess.run(compiler + ['-swift-version', '5', source, root / test, '-o', binary],
                           cwd=root, check=True, timeout=180)
            subprocess.run([binary], cwd=root, check=True, timeout=90)
    subprocess.run(['node', 'Tests/AyuPythonRegression/Runtime.cjs'], cwd=root, check=True, timeout=120)
    subprocess.run([sys.executable, 'Tests/AyuProfileRegression/run.py'], cwd=root, check=True, timeout=180)
    subprocess.run([sys.executable, 'Tests/AyuProfileRegression/run_header.py'], cwd=root, check=True, timeout=180)
    subprocess.run([sys.executable, 'Tests/AyuLinkConsentRegression/run.py'], cwd=root, check=True, timeout=180)
    subprocess.run([sys.executable, 'Tests/AyuSettingsBackupRegression/run.py'], cwd=root, check=True, timeout=180)
    subprocess.run([sys.executable, 'Tests/AyuPerformanceRegression/run.py'], cwd=root, check=True, timeout=180)
    subprocess.run([sys.executable, 'Tests/AyuParticleDialRegression/run.py'], cwd=root, check=True, timeout=180)


if __name__ == '__main__':
    check(Path(__file__).resolve().parents[1])
