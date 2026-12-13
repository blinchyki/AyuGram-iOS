import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil

from ayugram_ci import verify_ipa
from ayugram_integrity import fingerprint


def file_hash(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def check_run(run, jobs, run_id, repository):
    if (run.get('path') != '.github/workflows/ayugram-ios.yml'
            or run.get('event') != 'workflow_dispatch'
            or str(run.get('id')) != run_id
            or (run.get('head_repository') or {}).get('full_name') != repository
            or run.get('status') != 'completed' or run.get('conclusion') != 'success'):
        raise ValueError('Expected a completed, successful AyuGram iOS build in this repository')
    number, attempt = run.get('run_number'), run.get('run_attempt')
    if type(number) is not int or type(attempt) is not int or number < 1 or not 1 <= attempt <= 99:
        raise ValueError('Invalid run number or attempt')
    variants = set()
    for job in jobs['jobs']:
        match = re.fullmatch(r'AyuGram (custom|standard)', job['name'])
        if not match:
            continue
        if job['conclusion'] != 'success' or match[1] in variants:
            raise ValueError('Failed or duplicate variant job')
        variants.add(match[1])
    if not variants:
        raise ValueError('No AyuGram build jobs found')
    return 200000 + number * 100 + attempt, variants


def prepare(incoming, output, build, variants):
    verified = {}
    for variant in sorted(variants):
        directory = incoming / f'ayugram-{variant}-{build}'
        manifest_path = directory / 'build-manifest.json'
        ipa = directory / f'AyuGram-{variant}-unsigned.ipa'
        if (directory.is_symlink() or manifest_path.is_symlink() or ipa.is_symlink()
                or not manifest_path.is_file() or not ipa.is_file()
                or set(directory.glob('*.ipa')) != {ipa}):
            raise ValueError(f'Missing or ambiguous {variant} artifact for {build}')
        manifest = json.loads(manifest_path.read_text())
        if (manifest.get('status') != 'success' or manifest.get('variant') != variant
                or manifest.get('build_number') != build or manifest.get('ipa') != ipa.name
                or not re.fullmatch('[a-f0-9]{40}', manifest.get('source_commit', ''))):
            raise ValueError(f'Invalid {variant} build manifest')
        if file_hash(ipa) != manifest.get('sha256'):
            raise ValueError(f'Wrong SHA-256 for {variant} IPA')
        expected = manifest.get('app') or {}
        bundle = expected.get('CFBundleIdentifier')
        if not bundle or str(expected.get('CFBundleVersion')) != str(build) or verify_ipa(ipa, bundle) != expected:
            raise ValueError(f'IPA metadata does not match {variant} build {build}')
        integrity = fingerprint(ipa, build)
        integrity.update(ipa_sha256=manifest['sha256'], variant=variant, configuration=manifest.get('configuration'))
        verified[variant] = (ipa, manifest['source_commit'], integrity)
    if not verified:
        raise ValueError('No verified IPA')
    output.mkdir()
    for variant, (ipa, _, integrity) in verified.items():
        stem = f'AyuGram-{variant}-{build}'
        shutil.copyfile(ipa, output / f'{stem}.ipa')
        (output / f'{stem}.integrity.json').write_text(json.dumps(integrity, indent=1, sort_keys=True) + '\n')
    return verified['standard' if 'standard' in verified else 'custom'][1]


def verify_publish(directory, build):
    if type(build) is not int or build <= 0:
        raise ValueError('Invalid release number')
    files = {p.name for p in directory.iterdir()}
    variants = ['custom']
    if f'AyuGram-standard-{build}.ipa' in files:
        variants.append('standard')
    expected = {f'AyuGram-{variant}-{build}.{ext}' for variant in variants for ext in ('ipa', 'integrity.json')}
    if files != expected:
        raise ValueError('Expected exactly the release IPA and integrity file for each variant')
    for variant in variants:
        stem = f'AyuGram-{variant}-{build}'
        ipa, metadata = directory / f'{stem}.ipa', directory / f'{stem}.integrity.json'
        if (not ipa.is_file() or ipa.is_symlink() or not metadata.is_file()
                or metadata.is_symlink() or metadata.stat().st_size >= 262144):
            raise ValueError(f'Invalid {variant} files')
        integrity = json.loads(metadata.read_text())
        if (not isinstance(integrity, dict) or integrity.get('build') != build or integrity.get('variant') != variant
                or integrity.get('configuration') != 'release_arm64'):
            raise ValueError(f'Expected a release build for {variant}. Re-attach using the latest workflow.')
        digest = file_hash(ipa)
        if digest != integrity.get('ipa_sha256') or fingerprint(ipa, build)['images'] != integrity.get('images'):
            raise ValueError(f'{variant} IPA does not match the attached release')
        if variant == 'custom':
            custom_hash = digest
    return custom_hash


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('step', choices=('check', 'prepare', 'publish'))
    args = parser.parse_args()
    if args.step == 'publish':
        print(verify_publish(Path(os.environ['RUNNER_TEMP']) / 'ayu-publish', int(os.environ['BUILD'])))
        raise SystemExit(0)
    build, variants = check_run(json.loads(Path('run.json').read_text()), json.loads(Path('jobs.json').read_text()),
                                os.environ['RUN_ID'], os.environ['GITHUB_REPOSITORY'])
    if args.step == 'check':
        for variant in sorted(variants):
            print(f'ayugram-{variant}-{build}')
    else:
        commit = prepare(Path('incoming'), Path('prepared'), build, variants)
        print(f'build={build}')
        print(f'source_commit={commit}')
