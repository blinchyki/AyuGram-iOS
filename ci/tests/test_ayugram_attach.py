import hashlib
import json
from pathlib import Path
import plistlib
import sys
import tempfile
import unittest
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from ayugram_attach import check_run, prepare, verify_publish
from test_integrity import macho


class AttachTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.incoming = Path(tmp.name) / 'incoming'
        self.output = Path(tmp.name) / 'prepared'
        self.run_info = dict(id=12, path='.github/workflows/ayugram-ios.yml', event='workflow_dispatch',
                             head_repository={'full_name': 'owner/ayu'}, status='completed',
                             conclusion='success', run_number=10, run_attempt=2)
        self.jobs = {'jobs': [dict(name='AyuGram custom', conclusion='success')]}
        self.build = 201002

    def artifact(self, variant='custom', version=None, **changes):
        folder = self.incoming / f'ayugram-{variant}-{self.build}'
        folder.mkdir(parents=True, exist_ok=True)
        ipa = folder / f'AyuGram-{variant}-unsigned.ipa'
        app = dict(CFBundleIdentifier='org.test.ayu', CFBundleShortVersionString='13.5',
                   CFBundleVersion=str(self.build), CFBundleSupportedPlatforms=['iPhoneOS'])
        with zipfile.ZipFile(ipa, 'w') as archive:
            info = dict(app, CFBundleExecutable='Telegram', CFBundleVersion=version or str(self.build))
            archive.writestr('Payload/Telegram.app/Info.plist', plistlib.dumps(info))
            archive.writestr('Payload/Telegram.app/Telegram', macho(b'test' * 16))
        manifest = dict(variant=variant, app=app, build_number=self.build, status='success', configuration='release_arm64',
                        ipa=ipa.name, source_commit=('a' if variant == 'custom' else 'b') * 40,
                        sha256=hashlib.sha256(ipa.read_bytes()).hexdigest())
        manifest.update(changes)
        (folder / 'build-manifest.json').write_text(json.dumps(manifest))
        return ipa

    def test_only_successful_build_jobs(self):
        self.assertEqual(check_run(self.run_info, self.jobs, '12', 'owner/ayu'), (self.build, {'custom'}))
        for fields in [dict(status='running'), dict(conclusion='failure'), dict(id=13), dict(path='other'),
                       dict(head_repository=None), dict(event='pull_request'), dict(run_attempt=0)]:
            with self.subTest(fields=fields), self.assertRaises(ValueError):
                check_run(dict(self.run_info, **fields), self.jobs, '12', 'owner/ayu')
        for jobs in [[], [dict(name='AyuGram standard', conclusion='failure')], self.jobs['jobs'] * 2]:
            with self.subTest(jobs=jobs), self.assertRaises(ValueError):
                check_run(self.run_info, {'jobs': jobs}, '12', 'owner/ayu')

    def test_both_variants(self):
        custom = self.artifact()
        standard = self.artifact('standard')
        self.assertEqual(prepare(self.incoming, self.output, self.build, {'custom', 'standard'}), 'b' * 40)
        for variant, ipa in [('standard', standard), ('custom', custom)]:
            self.assertEqual((self.output / f'AyuGram-{variant}-{self.build}.ipa').read_bytes(), ipa.read_bytes())
            integrity = json.loads((self.output / f'AyuGram-{variant}-{self.build}.integrity.json').read_text())
            self.assertEqual(integrity['build'], self.build)
            self.assertIn('Telegram', integrity['images'])
            self.assertEqual(integrity['ipa_sha256'], hashlib.sha256(ipa.read_bytes()).hexdigest())
        self.assertEqual(verify_publish(self.output, self.build), hashlib.sha256(custom.read_bytes()).hexdigest())
        (self.output / f'AyuGram-standard-{self.build}.ipa').write_bytes(b'incomplete')
        with self.assertRaises(ValueError):
            verify_publish(self.output, self.build)

    def test_publish_requires_matched_ipa_and_fingerprint(self):
        ipa = self.artifact()
        prepare(self.incoming, self.output, self.build, {'custom'})
        self.assertEqual(verify_publish(self.output, self.build), hashlib.sha256(ipa.read_bytes()).hexdigest())
        path = self.output / f'AyuGram-custom-{self.build}.integrity.json'
        saved = json.loads(path.read_text())
        for field in [dict(ipa_sha256=None), dict(build=1), dict(variant='standard'), dict(images={}),
                      dict(configuration='debug_arm64')]:
            path.write_text(json.dumps(dict(saved, **field)))
            with self.subTest(field=field), self.assertRaises(ValueError):
                verify_publish(self.output, self.build)
        path.unlink()
        with self.assertRaises(ValueError):
            verify_publish(self.output, self.build)

    def test_publish_never_announces_missing_custom(self):
        self.artifact('standard')
        prepare(self.incoming, self.output, self.build, {'standard'})
        with self.assertRaises(ValueError):
            verify_publish(self.output, self.build)

    def test_publish_rejects_unexpected_or_wrong_build(self):
        self.artifact()
        prepare(self.incoming, self.output, self.build, {'custom'})
        with self.assertRaises(ValueError):
            verify_publish(self.output, self.build + 1)
        (self.output / 'other.ipa').write_bytes(b'other')
        with self.assertRaises(ValueError):
            verify_publish(self.output, self.build)

    def test_missing_or_failed_variant_blocks_whole_release(self):
        self.artifact()
        for state in [None, 'running', 'failed']:
            if state:
                self.artifact('standard', status=state)
            with self.assertRaises(ValueError):
                prepare(self.incoming, self.output, self.build, {'custom', 'standard'})
            self.assertFalse(self.output.exists())

    def test_invalid_artifacts_fail_before_preparation(self):
        for change in [dict(sha256='0' * 64), dict(build_number=1), dict(ipa='wrong.ipa'),
                       dict(source_commit='not-a-commit'), dict(version='1')]:
            self.artifact(**change)
            with self.subTest(change=change), self.assertRaises(ValueError):
                prepare(self.incoming, self.output, self.build, {'custom'})
            self.assertFalse(self.output.exists())
        ipa = self.artifact()
        manifest = ipa.parent / 'build-manifest.json'
        manifest.write_text(json.dumps(dict(json.loads(manifest.read_text()), variant='standard')))
        with self.assertRaises(ValueError):
            prepare(self.incoming, self.output, self.build, {'custom'})
        ipa.unlink()
        with self.assertRaises(ValueError):
            prepare(self.incoming, self.output, self.build, {'custom'})
        self.assertFalse(self.output.exists())
