#!/usr/bin/env python3
"""Read-only validation of an operator-qualified Preview/Dev draft release.

The operator still performs the channel's full qualification. This helper binds
that record to an immutable source, exact draft assets and the actual signed APK.
It never signs, uploads, replaces assets, creates tags or publishes a release.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
from types import SimpleNamespace
from urllib.request import Request, urlopen
import zipfile

from channel_build import configuration, validate_version
from verify_release_apk import verify

SOURCE_REPO = 'Dash1971/maia-chess-android'
FEEDS = {
    'preview': 'Dash1971/maia-chess-android-preview',
    'dev': 'Dash1971/maia-chess-android-preview-dev',
}
SHA = re.compile(r'[0-9a-f]{40}')
HASH = re.compile(r'[0-9a-f]{64}')
BASE_CHECKS = {'automated_checks', 'changed_feature_smoke'}
PREVIEW_CHECKS = {
    'canonical_linux_build', 'independent_linux_reproduction',
    'signature_reconstruction', 'arm64_real_79m_smoke',
    'signed_upgrade', 'pgn_save_share', 'security_review',
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def gh(*args, output=None):
    result = subprocess.run(['gh', *map(str, args)], stdout=output or subprocess.PIPE,
                            stderr=subprocess.PIPE, check=False)
    require(result.returncode == 0, 'GitHub read failed; inspect the requested draft/access separately.')
    return None if output else json.loads(result.stdout)


def public_api(path):
    url = 'https://api.github.com/repos/' + SOURCE_REPO + '/' + path
    with urlopen(Request(url, headers={'User-Agent': 'Mobile-Maia-channel-release'}), timeout=30) as response:
        raw = response.read(4 * 1024 * 1024 + 1)
    require(len(raw) <= 4 * 1024 * 1024, 'Oversized public source response.')
    return json.loads(raw)


def validate_manifest(record, repository, source):
    require(type(record.get('schema')) is int and record['schema'] == 1, 'Unsupported qualification schema.')
    channel = record.get('channel')
    require(channel in FEEDS and FEEDS[channel] == repository, 'Channel/release repository mismatch; Stable is forbidden.')
    require(isinstance(source, str) and SHA.fullmatch(source), 'Use a full lowercase source commit.')
    require(record.get('source_repository') == SOURCE_REPO and record.get('source_commit') == source,
            'Qualification is bound to a different canonical source.')
    version, code = record.get('version_name'), record.get('version_code')
    require(type(code) is int, 'Version code must be an integer.')
    validate_version(channel, version, str(code))
    require(record.get('tag') == 'v' + version, 'Release tag does not match the qualified version.')
    apk = record.get('apk', {})
    require(isinstance(apk.get('name'), str) and re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]*\.apk', apk['name']),
            'APK asset name must be a plain filename.')
    require(isinstance(apk.get('sha256'), str) and HASH.fullmatch(apk['sha256']), 'Invalid signed APK hash.')
    require(type(apk.get('bytes')) is int and apk['bytes'] > 0, 'Invalid APK byte count.')
    config = configuration(channel)
    require(record.get('package') == config['package'] and record.get('signer_sha256') == config['signer_sha256']
            and record.get('model_sha256') == config['model_sha256'], 'Established channel identity changed.')
    checks = record.get('checks', {})
    required = BASE_CHECKS | (PREVIEW_CHECKS if channel == 'preview' else set())
    for name in required:
        item = checks.get(name, {})
        require(item.get('status') == 'passed' and item.get('source_commit') == source
                and item.get('signed_apk_sha256') == apk['sha256'], 'Missing/source-mismatched qualification: ' + name)
    if channel == 'preview':
        left, right = record.get('canonical_unsigned_sha256'), record.get('independent_unsigned_sha256')
        require(isinstance(left, str) and HASH.fullmatch(left) and left == right,
                'Independent Linux APK must match canonical unsigned APK.')
        require(type(record.get('ci_run_id')) is int and record['ci_run_id'] > 0, 'Missing exact-source Linux CI run.')
        require(type(record.get('ci_artifact_id')) is int and record['ci_artifact_id'] > 0, 'Missing official CI provenance artifact.')
        require('CI_PROVENANCE.zip' in record.get('additional_assets', {}), 'Stage the exact compact CI provenance archive.')
    return channel


def newest_published(releases):
    candidates = [r for r in releases if r.get('draft') is False and r.get('published_at')
                  and any(a.get('name', '').endswith('.apk') for a in r.get('assets', []))]
    require(candidates, 'No published APK baseline found; do not guess an upgrade floor.')
    return max(candidates, key=lambda r: (r['published_at'], r['id']))


def check_live_version(record, latest, baseline, config):
    expected_url = 'https://github.com/' + FEEDS[record['channel']] + '/releases/tag/' + latest['tag_name']
    require(config['last_published_release'] == expected_url, 'Pinned release is stale compared with the live feed.')
    identity = baseline.get('identity', {})
    package = identity.get('name', baseline.get('package'))
    raw_code = identity.get('versionCode', baseline.get('version_code'))
    version = identity.get('versionName', baseline.get('version_name', baseline.get('version')))
    require(package == config['package'] and type(raw_code) in (str, int)
            and re.fullmatch(r'[1-9][0-9]*', str(raw_code)), 'Published baseline lacks a matching package/version code.')
    code = int(raw_code)
    require(latest['tag_name'] == 'v' + str(version), 'Published version metadata does not match its tag.')
    require(config['last_published_version_code'] == code, 'Pinned version code disagrees with the live baseline.')
    require(record['version_code'] > code, 'Candidate version code must exceed the newest published APK.')
    return code


def validate_ci_provenance(path, record, artifact):
    expected_name = 'channel-provenance-' + record['channel'] + '-' + record['source_commit']
    require(artifact.get('id') == record['ci_artifact_id'] and artifact.get('name') == expected_name
            and artifact.get('expired') is False, 'Wrong or expired official CI artifact.')
    require(artifact.get('workflow_run', {}).get('id') == record['ci_run_id']
            and artifact['workflow_run'].get('head_sha') == record['source_commit'], 'CI artifact source/run mismatch.')
    require(artifact.get('digest') == 'sha256:' + digest(path), 'Staged CI ZIP differs from GitHub artifact digest.')
    with zipfile.ZipFile(path) as archive:
        expected = {'apk.json', 'build-environment.txt', 'chess-upstream-review.json'}
        require(len(archive.namelist()) == len(set(archive.namelist())) and set(archive.namelist()) == expected,
                'Unexpected compact CI archive contents.')
        require(sum(f.file_size for f in archive.infolist()) <= 2 * 1024 * 1024, 'CI provenance archive is too large.')
        report = json.loads(archive.read('apk.json'))
        identity = report.get('identity', {})
        require(report.get('status') == 'passed' and report.get('channel') == record['channel']
                and report.get('apk_sha256') == record['canonical_unsigned_sha256'], 'Unsigned hash/channel differs from CI artifact.')
        require(identity.get('name') == record['package'] and identity.get('versionName') == record['version_name']
                and str(identity.get('versionCode')) == str(record['version_code']), 'CI artifact version/package differs from candidate.')
        provenance = archive.read('build-environment.txt').decode().splitlines()
        require('source_commit=' + record['source_commit'] in provenance
                and 'build_channel=' + record['channel'] in provenance and 'runner_os=Linux' in provenance,
                'CI provenance does not bind canonical Linux source/channel.')


def assets_snapshot(release):
    return sorted([{'id': a['id'], 'name': a['name'], 'size': a['size'], 'digest': a.get('digest')}
                   for a in release['assets']], key=lambda a: a['id'])


def metadata_digest(release):
    fields = {key: release.get(key) for key in
              ('id', 'tag_name', 'target_commitish', 'name', 'body', 'draft', 'prerelease')}
    return hashlib.sha256(json.dumps(fields, sort_keys=True).encode()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', required=True, choices=tuple(FEEDS.values()))
    parser.add_argument('--release-id', required=True, type=int)
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--qualification-sha256', required=True)
    parser.add_argument('--scratch', required=True, type=Path)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--sdk-root', type=Path)
    parser.add_argument('--canonical-unsigned-apk', type=Path)
    parser.add_argument('--independent-unsigned-apk', type=Path)
    args = parser.parse_args()
    require(args.release_id > 0 and SHA.fullmatch(args.source_sha), 'Invalid release ID/source SHA.')
    require(HASH.fullmatch(args.qualification_sha256), 'Use the locally verified qualification hash.')
    root = Path(__file__).resolve().parents[1]
    marker = json.loads((args.scratch / '.maia-release-scratch.json').read_text())
    require(Path(marker['repo']).resolve() == root and Path(marker['scratch']).resolve() == args.scratch.resolve(),
            'Use this checkout\'s checked task-owned scratch.')
    require(subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD']).decode().strip() == args.source_sha,
            'Validator checkout differs from the qualified source.')
    require(not subprocess.check_output(['git', '-C', str(root), 'status', '--porcelain', '--untracked-files=normal']).strip(),
            'Use the clean reviewed frozen-source checkout for local validation.')
    downloads = args.scratch / 'draft-validation'
    downloads.mkdir(exist_ok=False)
    comparison = public_api('compare/' + args.source_sha + '...preview')
    require(comparison.get('status') in ('ahead', 'identical'), 'Source is not merged into canonical preview.')
    release = gh('api', f'repos/{args.repository}/releases/{args.release_id}')
    require(release['draft'] is True and release['prerelease'] is True, 'Only an existing draft prerelease may be validated.')
    snapshot = assets_snapshot(release)
    names = [a['name'] for a in snapshot]
    require(len(names) == len(set(names)), 'Duplicate draft asset names.')
    manifest_assets = [a for a in snapshot if a['name'] == 'CHANNEL_QUALIFICATION.json']
    require(len(manifest_assets) == 1, 'Missing qualification manifest.')

    def download(asset):
        require(re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]*', asset['name']), 'Unsafe asset filename.')
        path = downloads / asset['name']
        with path.open('xb') as stream:
            gh('api', f'repos/{args.repository}/releases/assets/{asset["id"]}',
               '-H', 'Accept: application/octet-stream', output=stream)
        require(path.stat().st_size == asset['size'], 'Draft asset size mismatch.')
        require(asset.get('digest') == 'sha256:' + digest(path), 'GitHub draft asset digest mismatch.')
        return path

    manifest_path = download(manifest_assets[0])
    require(digest(manifest_path) == args.qualification_sha256, 'Qualification manifest changed after local review.')
    manifest = json.loads(manifest_path.read_bytes())
    channel = validate_manifest(manifest, args.repository, args.source_sha)
    # Read every page: GitHub list ordering is not a version-code guarantee.
    published = []
    for page in range(1, 21):
        rows = gh('api', f'repos/{args.repository}/releases?per_page=100&page={page}')
        require(isinstance(rows, list), 'Malformed published-release inventory.')
        published.extend(rows)
        if len(rows) < 100:
            break
    else:
        raise ValueError('Published release inventory exceeded the bounded scan.')
    latest = newest_published(published)
    baseline_names = ('CHANNEL_QUALIFICATION.json', 'BUILD_VERIFICATION.json', 'verification.json')
    baseline_asset = next((a for name in baseline_names for a in latest['assets'] if a['name'] == name), None)
    require(baseline_asset is not None, 'Newest published release lacks verifiable version metadata.')
    baseline = gh('api', f'repos/{args.repository}/releases/assets/{baseline_asset["id"]}', '-H', 'Accept: application/octet-stream')
    baseline_code = check_live_version(manifest, latest, baseline, configuration(channel))
    require(release['tag_name'] == manifest['tag'], 'Draft tag differs from qualification.')
    tag = gh('api', f'repos/{args.repository}/git/ref/tags/{manifest["tag"]}')['object']
    for _ in range(5):
        if tag['type'] != 'tag':
            break
        tag = gh('api', f'repos/{args.repository}/git/tags/{tag["sha"]}')['object']
    require(tag['type'] == 'commit' and tag['sha'] == args.source_sha, 'Release tag does not preserve exact canonical source.')
    if channel == 'preview':
        run = public_api('actions/runs/' + str(manifest['ci_run_id']))
        require(run.get('head_sha') == args.source_sha and run.get('event') == 'workflow_dispatch'
                and run.get('status') == 'completed' and run.get('conclusion') == 'success',
                'Exact-source manual CI has not passed.')
        jobs = public_api('actions/runs/' + str(manifest['ci_run_id']) + '/jobs?per_page=100')
        require(any(j['name'] == 'android' and j['conclusion'] == 'success' for j in jobs['jobs']),
                'Canonical unsigned Android build did not pass.')
        proof_assets = [a for a in snapshot if a['name'] == 'CI_PROVENANCE.zip']
        require(len(proof_assets) == 1, 'Missing compact CI provenance ZIP.')
        proof = download(proof_assets[0])
        official = public_api('actions/artifacts/' + str(manifest['ci_artifact_id']))
        validate_ci_provenance(proof, manifest, official)
        for path, field in ((args.canonical_unsigned_apk, 'canonical_unsigned_sha256'),
                            (args.independent_unsigned_apk, 'independent_unsigned_sha256')):
            require(path is not None and path.is_file() and digest(path) == manifest[field],
                    'Local canonical/independent APK bytes do not match the qualified CI hash.')
    apk_assets = [a for a in snapshot if a['name'].endswith('.apk')]
    require(len(apk_assets) == 1 and apk_assets[0]['name'] == manifest['apk']['name'], 'Unexpected draft APK set.')
    apk = download(apk_assets[0])
    require(digest(apk) == manifest['apk']['sha256'] and apk.stat().st_size == manifest['apk']['bytes'],
            'Draft APK is not the locally qualified artifact.')
    report = verify(SimpleNamespace(apk=apk, sdk_root=args.sdk_root, build_tools_version='36.0.0',
        package=None, channel=channel, version_name=manifest['version_name'], version_code=manifest['version_code'],
        require_signature=True, expected_signer_sha256=None,
        allow_abi=['arm64-v8a'] if channel == 'dev' else ['armeabi-v7a', 'arm64-v8a', 'x86_64'],
        forbid_path=[], compare=args.independent_unsigned_apk if channel == 'preview' else None, allow_change=[]))
    require(report['apk_sha256'] == manifest['apk']['sha256'], 'APK changed during verification.')
    if channel == 'preview':
        import apksigcopier
        reconstructed = downloads / 'reconstructed.apk'
        require(not reconstructed.exists(), 'Do not reuse an older signature reconstruction.')
        apksigcopier.do_copy(str(apk), str(args.independent_unsigned_apk), str(reconstructed),
                            exclude=apksigcopier.exclude_meta)
        require(digest(reconstructed) == manifest['apk']['sha256'], 'Independent signature reconstruction differs.')
    # Every uploaded public asset must be named and hashed by the reviewed manifest.
    expected = manifest.get('additional_assets', {})
    require(set(names) == {manifest['apk']['name'], 'CHANNEL_QUALIFICATION.json', *expected},
            'Unexpected or missing public release assets.')
    for asset in snapshot:
        if asset['name'] in expected:
            require(asset.get('digest') == 'sha256:' + expected[asset['name']], 'Additional asset digest mismatch.')
    final = gh('api', f'repos/{args.repository}/releases/{args.release_id}')
    require(assets_snapshot(final) == snapshot and metadata_digest(final) == metadata_digest(release),
            'Draft changed while verification was running.')
    output = {'schema': 1, 'repository': args.repository, 'release_id': args.release_id,
              'source_commit': args.source_sha, 'tag': manifest['tag'], 'channel': channel,
              'qualification_sha256': args.qualification_sha256,
              'assets': snapshot, 'metadata_sha256': metadata_digest(release), 'status': 'passed',
              'baseline': {'release_id': latest['id'], 'tag': latest['tag_name'], 'version_code': baseline_code,
                           'metadata_sha256': metadata_digest(latest), 'assets': assets_snapshot(latest)}}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(output, sort_keys=True) + '\n')
    print('Local draft validation passed; upload this sealed result as CHANNEL_PUBLICATION.json. No publication performed.')


if __name__ == '__main__':
    main()
