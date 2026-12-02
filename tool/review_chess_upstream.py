#!/usr/bin/env python3
"""Bounded chess-library review before builds; no dependency resolution or APK input."""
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
INPUTS = ('pubspec.yaml', 'pubspec.lock', 'third_party/chessground/pubspec.yaml')
REF_URL = 'https://api.github.com/repos/lichess-org/mobile/git/ref/heads/main'
VERSION = re.compile(r'(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?')
MAX_BYTES = 2 * 1024 * 1024


def require(condition, message):
    if not condition:
        raise ValueError(message)


def version(value):
    require(isinstance(value, str) and VERSION.fullmatch(value), 'Invalid semantic version.')
    match = VERSION.fullmatch(value)
    return (*map(int, match.group(1, 2, 3)), match[4] is None, match[4] or '')


def section(text, name, indent=0):
    lines = text.splitlines()
    starts = [i for i, line in enumerate(lines) if line == ' ' * indent + name + ':']
    require(len(starts) == 1, f'Missing or duplicate {name} section.')
    start = starts[0] + 1
    end = next((i for i in range(start, len(lines))
                if re.match(r'^[A-Za-z_][\w-]*:', lines[i])), len(lines)) if indent == 0 else len(lines)
    if indent:
        end = next((i for i in range(start, len(lines))
                    if re.match(r'^ {0,' + str(indent) + r'}[\w-]+:', lines[i])), len(lines))
    return '\n'.join(lines[start:end])


def scalar(text, key, indent=0):
    values = re.findall(r'^' + ' ' * indent + re.escape(key) + r':\s*([^\n]+)$', text, re.M)
    require(len(values) == 1, f'Missing or duplicate scalar {key}.')
    value = values[0].strip()
    if value.startswith(('"', "'")):
        quote = value[0]
        end = value.find(quote, 1)
        tail = value[end + 1:].strip()
        require(end > 0 and (not tail or tail.startswith('#')), f'Unsupported {key} scalar.')
        return value[1:end]
    return value.split(' #', 1)[0].strip()


def pins(contents):
    app = section(contents['pubspec.yaml'], 'dependencies')
    scalar(app, 'dartchess', 2)
    require(scalar(section(app, 'chessground', 2), 'path', 4) == 'third_party/chessground',
            'App must use the reviewed vendored Chessground path.')
    vendor = contents[INPUTS[2]]
    require(scalar(vendor, 'name') == 'chessground', 'Wrong vendored package.')
    installed = {'chessground': scalar(vendor, 'version')}
    locked = section(contents['pubspec.lock'], 'packages')
    board = section(locked, 'chessground', 2)
    require(scalar(board, 'source', 4) == 'path' and
            scalar(board, 'path', 6) == 'third_party/chessground' and
            scalar(board, 'version', 4) == installed['chessground'], 'Vendored/locked Chessground mismatch.')
    rules = section(locked, 'dartchess', 2)
    require(scalar(rules, 'source', 4) == 'hosted' and scalar(rules, 'url', 6) == 'https://pub.dev',
            'dartchess must be locked to official Pub.')
    installed['dartchess'] = scalar(rules, 'version', 4)
    for value in installed.values():
        version(value)
    return installed


def source_snapshot(root, commit=None):
    def git(*args):
        return subprocess.check_output(['git', '-C', str(root), *args], stderr=subprocess.PIPE)
    sha = commit or git('rev-parse', 'HEAD').decode().strip()
    require(re.fullmatch(r'[0-9a-f]{40}', sha), 'A full source commit is required.')
    require(git('rev-parse', '--verify', sha + '^{commit}').decode().strip() == sha, 'Unknown source commit.')
    data = {path: git('show', sha + ':' + path) if commit else (root / path).read_bytes() for path in INPUTS}
    return {'commit': sha, 'clean': True if commit else not git('status', '--porcelain', '--untracked-files=normal').strip(),
            'inputs_sha256': {path: hashlib.sha256(value).hexdigest() for path, value in data.items()},
            'pins': pins({path: value.decode('utf-8') for path, value in data.items()})}


def fetch(url):
    headers = {'User-Agent': 'Mobile-Maia-chess-review/1', 'Accept': 'application/json'}
    if url.startswith('https://api.github.com/') and os.environ.get('GITHUB_TOKEN'):
        headers['Authorization'] = 'Bearer ' + os.environ['GITHUB_TOKEN']
    with urlopen(Request(url, headers=headers), timeout=10) as response:
        data = response.read(MAX_BYTES + 1)
    require(len(data) <= MAX_BYTES, 'Official response exceeds review size limit.')
    return data


def timestamp(value):
    require(isinstance(value, str), 'Missing dated review/source metadata.')
    checked = datetime.fromisoformat(value.replace('Z', '+00:00'))
    require(checked.tzinfo is not None, 'Review/source date needs a timezone.')
    return checked


def latest_stable(data, name):
    require(isinstance(data, dict) and data.get('name') == name and isinstance(data.get('versions'), list), 'Malformed Pub package metadata.')
    require(all(isinstance(row, dict) for row in data['versions']), 'Malformed Pub version entry.')
    stable = [row for row in data['versions'] if version(row.get('version'))[3] and not row.get('retracted', False)]
    require(stable, 'Pub contains no stable release.')
    latest = max(stable, key=lambda row: version(row['version']))
    require(isinstance(latest.get('pubspec'), dict) and latest['pubspec'].get('name') == name and
            latest['pubspec'].get('version') == latest['version'], 'Inconsistent Pub version metadata.')
    timestamp(latest.get('published'))
    environment = latest['pubspec'].get('environment')
    require(isinstance(environment, dict) and isinstance(environment.get('sdk'), str), 'Missing Pub SDK metadata.')
    return {'version': latest['version'], 'published': latest['published'], 'environment': environment,
            'url': f'https://pub.dev/packages/{name}/versions/{latest["version"]}',
            'changelog': f'https://pub.dev/packages/{name}/versions/{latest["version"]}/changelog'}


def baseline(constraint):
    require(isinstance(constraint, str) and re.fullmatch(r'\^?\d+\.\d+\.\d+', constraint),
            'Unsupported Lichess dependency constraint; review its source explicitly.')
    return constraint.lstrip('^')


def package_status(installed, latest, constraint):
    target = baseline(constraint)
    if version(installed) < version(latest) or version(installed) < version(target):
        return 'OUTDATED'
    return 'CURRENT' if version(installed)[3] else 'PRERELEASE'


def review(source, get=None, rationales=None, now=None):
    report = {'schema': 1, 'mode': 'live', 'checked_at': (now or datetime.now(timezone.utc)).isoformat(),
              'source': source, 'status': 'UNAVAILABLE', 'packages': {}, 'sources': {}}
    get = get or fetch
    url = REF_URL
    try:
        raw = get(url)
        ref = json.loads(raw)
        sha = ref['object']['sha']
        require(ref['object']['type'] == 'commit' and re.fullmatch(r'[0-9a-f]{40}', sha), 'Malformed Lichess main reference.')
        url = f'https://raw.githubusercontent.com/lichess-org/mobile/{sha}/pubspec.yaml'
        pubspec = get(url)
        deps = section(pubspec.decode('utf-8'), 'dependencies')
        report['lichess'] = {'commit': sha, 'pubspec_url': url,
                             'pubspec_sha256': hashlib.sha256(pubspec).hexdigest()}
        report['sources'][REF_URL] = hashlib.sha256(raw).hexdigest()
        for name in PACKAGES:
            url = 'https://pub.dev/api/packages/' + name
            raw = get(url)
            newest = latest_stable(json.loads(raw), name)
            constraint = scalar(deps, name, 2)
            status = package_status(source['pins'][name], newest['version'], constraint)
            rationale = (rationales or {}).get(name, '').strip()
            report['packages'][name] = {'installed': source['pins'][name], 'latest_stable': newest,
                'lichess_constraint': constraint, 'status': status, 'rationale': rationale or None,
                'decision': 'defer' if status == 'OUTDATED' and rationale else
                            'upgrade_required' if status == 'OUTDATED' else status.lower()}
            report['sources'][url] = hashlib.sha256(raw).hexdigest()
        report['status'] = 'OUTDATED' if any(p['status'] == 'OUTDATED' for p in report['packages'].values()) else 'REVIEWED'
    except (OSError, ValueError, KeyError, TypeError) as error:
        report['unavailable'] = {'source': url, 'category': type(error).__name__}
    return report


def validate_receipt(report, source, *, publication=False, now=None):
    require(isinstance(report, dict) and report.get('schema') == 1 and report.get('mode') == 'live', 'Not an original live-review receipt.')
    require(report.get('source') == source and source['clean'], 'Review source commit/pins/input hashes differ or source is dirty.')
    require(report.get('status') in ('REVIEWED', 'OUTDATED'), 'Official review is unavailable/incomplete.')
    age = (now or datetime.now(timezone.utc)) - timestamp(report.get('checked_at'))
    require(age >= -timedelta(minutes=5), 'Review is future-dated.')
    if publication:
        require(age <= timedelta(hours=24), 'New release needs a live review within 24 hours, not historical-only evidence.')
    lichess = report.get('lichess', {})
    sha = lichess.get('commit', '')
    require(re.fullmatch(r'[0-9a-f]{40}', sha), 'Missing pinned Lichess reference.')
    require(lichess.get('pubspec_url') == f'https://raw.githubusercontent.com/lichess-org/mobile/{sha}/pubspec.yaml',
            'Unexpected Lichess source URL.')
    require(re.fullmatch(r'[0-9a-f]{64}', lichess.get('pubspec_sha256', '')), 'Missing Lichess source hash.')
    sources = report.get('sources', {})
    require(set(sources) == {REF_URL, *('https://pub.dev/api/packages/' + name for name in PACKAGES)} and
            all(re.fullmatch(r'[0-9a-f]{64}', value) for value in sources.values()), 'Missing official source hashes.')
    require(set(report.get('packages', {})) == set(PACKAGES), 'Incomplete package review.')
    for name in PACKAGES:
        row = report['packages'][name]
        newest = row['latest_stable']
        require(version(newest['version'])[3], 'Review selected a prerelease as latest stable.')
        timestamp(newest['published'])
        url = f'https://pub.dev/packages/{name}/versions/{newest["version"]}'
        require(newest.get('url') == url and newest.get('changelog') == url + '/changelog', 'Unexpected Pub/changelog source.')
        require(isinstance(newest.get('environment', {}).get('sdk'), str), 'Missing source SDK information.')
        require(row['installed'] == source['pins'][name] and
                row['status'] == package_status(row['installed'], newest['version'], row['lichess_constraint']),
                'Inconsistent installed/target package result.')
        expected = ('defer' if row.get('rationale') else 'upgrade_required') if row['status'] == 'OUTDATED' else row['status'].lower()
        require(row.get('decision') == expected, 'Inconsistent upgrade/deferral decision.')
        if publication and row['status'] == 'OUTDATED':
            require(isinstance(row.get('rationale'), str) and row['rationale'].strip(),
                    f'{name} is OUTDATED: a dated upgrade/deferral rationale is required.')
    require(report['status'] == ('OUTDATED' if any(row['status'] == 'OUTDATED' for row in report['packages'].values()) else 'REVIEWED'), 'Inconsistent overall review result.')
    return report


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--reproduce', type=Path, default=os.environ.get('MAIA_CHESS_REVIEW_RECEIPT') or None)
    parser.add_argument('--validate-publication', type=Path, help='Validate retained live review freshness and decisions without fetching.')
    parser.add_argument('--require-decisions', action='store_true', help='Fresh publication review; reasons only for OUTDATED packages.')
    args = parser.parse_args(argv)
    try:
        source = source_snapshot(args.root)
        if args.validate_publication:
            require(not args.reproduce, 'Choose publication validation or reproduction, not both.')
            validate_receipt(json.loads(args.validate_publication.read_bytes()), source, publication=True)
            print('Dated publication review and any required deferrals validated for this source.')
            return 0
        if args.reproduce:
            require(not args.require_decisions, 'Historical reproduction does not perform a fresh publication review.')
            data = args.reproduce.read_bytes()
            report = validate_receipt(json.loads(data), source)
            print('HISTORICAL REPRODUCTION: source-bound review from ' + report['checked_at'] + '; no live sources checked.')
            return 0
        report = review(source, rationales={name: os.environ.get('MAIA_' + name.upper() + '_RATIONALE', '') for name in PACKAGES})
        output = args.output or args.root / 'release-checks/chess-upstream-review.json'
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(json.dumps(report, indent=2) + '\n')
        for name, row in report['packages'].items():
            print(f'{name}: {row["status"]}; installed {row["installed"]}; Pub stable {row["latest_stable"]["version"]}; Lichess {row["lichess_constraint"]}; ' +
                  ('explicit rationale recorded' if row['rationale'] else row['decision']))
        require(report['status'] != 'UNAVAILABLE', 'Official chess-library review UNAVAILABLE; see review receipt.')
        if args.require_decisions:
            validate_receipt(report, source, publication=True)
        return 0
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        print('Chess-library review failed: ' + (str(error) if isinstance(error, ValueError) else type(error).__name__), file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
