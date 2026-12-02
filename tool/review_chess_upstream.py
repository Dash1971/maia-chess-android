#!/usr/bin/env python3
"""Source-bound operator review; never resolves dependencies or changes APK inputs."""
import argparse
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
PACKAGES = ('chessground', 'dartchess')
INPUTS = ('pubspec.yaml', 'pubspec.lock', 'third_party/chessground/pubspec.yaml', 'lib/src/lichess/UPSTREAM.md')
REF_URL = 'https://api.github.com/repos/lichess-org/mobile/git/ref/heads/main'
MAX_BYTES = 2 * 1024 * 1024


def require(condition, message):
    if not condition:
        raise ValueError(message)


def version(value):
    match = re.fullmatch(r'(\d+)\.(\d+)\.(\d+)(?:-([\w.-]+))?(?:\+[\w.-]+)?', str(value))
    require(match, 'Invalid semantic version.')
    return (*map(int, match.group(1, 2, 3)), match[4] is None, match[4] or '')


def yaml_document(raw):
    import yaml  # Existing pinned operator dependency, not an application dependency.
    try:
        return yaml.safe_load(raw)
    except yaml.YAMLError as error:
        raise ValueError('Malformed YAML source.') from error


def pins(contents):
    app, lock, vendor = (yaml_document(contents[path]) for path in INPUTS[:3])
    require(app['dependencies']['chessground'] == {'path': 'third_party/chessground'}, 'Unexpected Chessground path.')
    board, rules = (lock['packages'][name] for name in PACKAGES)
    require(vendor['name'] == 'chessground' and board['source'] == 'path' and
            board['description']['path'] == 'third_party/chessground' and board['version'] == vendor['version'],
            'Vendored/locked Chessground mismatch.')
    require('dartchess' in app['dependencies'] and rules['source'] == 'hosted' and
            rules['description']['url'] == 'https://pub.dev', 'dartchess must use official Pub.')
    result = {'chessground': vendor['version'], 'dartchess': rules['version']}
    for value in result.values():
        version(value)
    return result


def source_snapshot(root, commit=None):
    def git(*args):
        return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.PIPE)
    sha = commit or git('rev-parse', 'HEAD').decode().strip()
    require(re.fullmatch(r'[0-9a-f]{40}', sha) and git('rev-parse', '--verify', sha + '^{commit}').decode().strip() == sha,
            'A known full source commit is required.')
    data = {path: git('show', sha + ':' + path) if commit else (root / path).read_bytes() for path in INPUTS}
    baseline = re.search(rb'Baseline: Lichess Mobile\s+\[`([0-9a-f]{40})`\]', data[INPUTS[3]])
    require(baseline, 'Missing UPSTREAM.md baseline commit.')
    return {'commit': sha, 'clean': True if commit else not git('status', '--porcelain', '--untracked-files=normal').strip(),
            'inputs_sha256': {path: hashlib.sha256(raw).hexdigest() for path, raw in data.items()},
            'pins': pins(data), 'lichess_baseline': baseline[1].decode()}


def fetch(url):
    headers = {'User-Agent': 'Mobile-Maia-chess-review/2'}
    if url.startswith('https://api.github.com/') and os.environ.get('GITHUB_TOKEN'):
        headers['Authorization'] = 'Bearer ' + os.environ['GITHUB_TOKEN']
    with urlopen(Request(url, headers=headers), timeout=10) as response:
        raw = response.read(MAX_BYTES + 1)
    require(len(raw) <= MAX_BYTES, 'Official response exceeds review size limit.')
    return raw


def timestamp(value):
    require(isinstance(value, str), 'Missing review/source date.')
    result = datetime.fromisoformat(value.replace('Z', '+00:00'))
    require(result.tzinfo is not None, 'Review/source date needs a timezone.')
    return result


def latest_stable(data, name):
    require(data['name'] == name, 'Wrong Pub package.')
    row = max((row for row in data['versions'] if version(row['version'])[3] and not row.get('retracted')),
              key=lambda row: version(row['version']))
    require(row['pubspec']['name'] == name and row['pubspec']['version'] == row['version'] and
            isinstance(row['pubspec']['environment']['sdk'], str), 'Inconsistent Pub metadata.')
    timestamp(row['published'])
    url = f'https://pub.dev/packages/{name}/versions/{row["version"]}'
    return {'version': row['version'], 'published': row['published'], 'environment': row['pubspec']['environment'],
            'url': url, 'changelog': url + '/changelog'}


def package_status(installed, latest, constraint):
    require(isinstance(constraint, str) and re.fullmatch(r'\^?\d+\.\d+\.\d+', constraint),
            'Unsupported pinned Lichess constraint; inspect compatibility explicitly.')
    return 'OUTDATED' if version(installed) < max(version(latest), version(constraint.lstrip('^'))) else (
        'CURRENT' if version(installed)[3] else 'PRERELEASE')


def review(source, get=None, rationales=None, now=None):
    report = {'schema': 2, 'mode': 'live', 'checked_at': (now or datetime.now(timezone.utc)).isoformat(),
              'source': source, 'status': 'UNAVAILABLE', 'packages': {}, 'sources': {}}
    url = REF_URL
    def read(target):
        nonlocal url
        url = target
        raw = (get or fetch)(url)
        report['sources'][url] = hashlib.sha256(raw).hexdigest()
        return raw
    def lichess(sha):
        require(re.fullmatch(r'[0-9a-f]{40}', sha), 'Invalid Lichess commit.')
        target = f'https://raw.githubusercontent.com/lichess-org/mobile/{sha}/pubspec.yaml'
        deps = yaml_document(read(target))['dependencies']
        return {'commit': sha, 'pubspec_url': target, 'dependencies': {name: deps[name] for name in PACKAGES}}
    try:
        report['lichess'] = lichess(source['lichess_baseline'])
        before_observation = dict(report['sources'])
        try:
            ref = json.loads(read(REF_URL))['object']
            require(ref['type'] == 'commit', 'Invalid current-main reference.')
            report['current_main'] = lichess(ref['sha'])  # Observation only.
        except (OSError, ValueError, KeyError, TypeError, ImportError) as error:
            report['current_main'] = {'status': 'UNAVAILABLE', 'source': url, 'category': type(error).__name__}
            report['sources'] = before_observation
        for name in PACKAGES:
            newest = latest_stable(json.loads(read('https://pub.dev/api/packages/' + name)), name)
            constraint = report['lichess']['dependencies'][name]
            status = package_status(source['pins'][name], newest['version'], constraint)
            rationale = (rationales or {}).get(name, '').strip() or None
            report['packages'][name] = {'installed': source['pins'][name], 'latest_stable': newest,
                'lichess_constraint': constraint, 'status': status, 'rationale': rationale}
        report['status'] = 'OUTDATED' if any(row['status'] == 'OUTDATED' for row in report['packages'].values()) else 'REVIEWED'
    except (OSError, ValueError, KeyError, TypeError, ImportError) as error:
        report['unavailable'] = {'source': url, 'category': type(error).__name__}
    return report


def validate_receipt(report, source, *, publication=False, now=None):
    require(report.get('schema') == 2 and report.get('mode') == 'live', 'Not an original live-review receipt.')
    require(report.get('source') == source and source['clean'], 'Review source/pins/hashes differ or source is dirty.')
    require(report.get('status') in ('REVIEWED', 'OUTDATED'), 'Official review is unavailable/incomplete.')
    age = (now or datetime.now(timezone.utc)) - timestamp(report['checked_at'])
    require(age >= -timedelta(minutes=5), 'Review is future-dated.')
    require(not publication or age <= timedelta(hours=24), 'New release needs review within 24 hours, not historical-only evidence.')
    require(report['lichess']['commit'] == source['lichess_baseline'], 'Wrong pinned Lichess baseline.')
    urls = {REF_URL, *('https://pub.dev/api/packages/' + name for name in PACKAGES)}
    observed = report['current_main']
    missing_observation = observed.get('status') == 'UNAVAILABLE'
    if missing_observation:
        require(observed.get('source') == REF_URL or re.fullmatch(
                r'https://raw\.githubusercontent\.com/lichess-org/mobile/[0-9a-f]{40}/pubspec\.yaml',
                str(observed.get('source'))), 'Unexpected observation source.')
        require(isinstance(observed.get('category'), str), 'Missing observation failure category.')
        urls.discard(REF_URL)
    for target in (report['lichess'],) if missing_observation else (report['lichess'], observed):
        sha = target['commit']
        require(re.fullmatch(r'[0-9a-f]{40}', sha) and target['pubspec_url'] ==
                f'https://raw.githubusercontent.com/lichess-org/mobile/{sha}/pubspec.yaml', 'Unexpected Lichess source.')
        urls.add(target['pubspec_url'])
    require(set(report['sources']) == urls and all(re.fullmatch(r'[0-9a-f]{64}', digest)
            for digest in report['sources'].values()), 'Missing official source hashes.')
    require(set(report['packages']) == set(PACKAGES), 'Incomplete package review.')
    for name, row in report['packages'].items():
        newest = row['latest_stable']
        timestamp(newest['published'])
        url = f'https://pub.dev/packages/{name}/versions/{newest["version"]}'
        require(version(newest['version'])[3] and isinstance(newest['environment']['sdk'], str) and
                newest['url'] == url and newest['changelog'] == url + '/changelog', 'Invalid stable release metadata.')
        require(row['installed'] == source['pins'][name] and row['lichess_constraint'] == report['lichess']['dependencies'][name] and
                row['status'] == package_status(row['installed'], newest['version'], row['lichess_constraint']), 'Inconsistent package result.')
        require(not publication or row['status'] != 'OUTDATED' or isinstance(row.get('rationale'), str) and row['rationale'].strip(),
                f'{name} is OUTDATED: an upgrade/deferral rationale is required.')
    require(report['status'] == ('OUTDATED' if any(row['status'] == 'OUTDATED' for row in report['packages'].values()) else 'REVIEWED'),
            'Inconsistent overall review result.')
    return report


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--reproduce', type=Path, default=os.environ.get('MAIA_CHESS_REVIEW_RECEIPT') or None)
    parser.add_argument('--validate-publication', type=Path)
    parser.add_argument('--require-decisions', action='store_true')
    args = parser.parse_args(argv)
    strict = bool(args.reproduce or args.validate_publication or args.require_decisions)
    try:
        source = source_snapshot(args.root)
        if args.reproduce or args.validate_publication:
            require(not (args.reproduce and (args.require_decisions or args.validate_publication)), 'Choose reproduction or fresh publication validation.')
            report = validate_receipt(json.loads((args.reproduce or args.validate_publication).read_bytes()), source,
                                      publication=bool(args.validate_publication))
            print(('HISTORICAL REPRODUCTION; no live sources checked: ' if args.reproduce else 'PUBLICATION REVIEW: ') + report['checked_at'])
            return 0
        report = review(source, rationales={name: os.environ.get('MAIA_' + name.upper() + '_RATIONALE', '') for name in PACKAGES})
    except (OSError, ValueError, KeyError, TypeError, ImportError, subprocess.CalledProcessError) as error:
        if args.reproduce or args.validate_publication:
            print('Evidence validation failed: ' + str(error), file=sys.stderr)
            return 1
        report = {'schema': 2, 'checked_at': datetime.now(timezone.utc).isoformat(), 'status': 'UNAVAILABLE',
                  'unavailable': {'source': 'local source/evidence', 'category': type(error).__name__, 'detail': str(error)}}
    output = args.output or args.root / 'release-checks/chess-upstream-review.json'
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2) + '\n')
    print('Chess-library review: ' + report['status'] + '; ' + str(output))
    if report.get('current_main', {}).get('status') == 'UNAVAILABLE':
        print('WARN: current Lichess main observation unavailable; see receipt.', file=sys.stderr)
    for name, row in report.get('packages', {}).items():
        print(f'{name}: {row["status"]}; installed {row["installed"]}; Pub {row["latest_stable"]["version"]}; pinned Lichess {row["lichess_constraint"]}')
    if report['status'] == 'UNAVAILABLE':
        print('WARN: review unavailable; see receipt. Ordinary build may continue; release qualification may not.', file=sys.stderr)
        return int(strict)
    if args.require_decisions:
        try:
            validate_receipt(report, source, publication=True)
        except (ValueError, KeyError, TypeError) as error:
            print(str(error), file=sys.stderr)
            return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
