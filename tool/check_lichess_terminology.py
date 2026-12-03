#!/usr/bin/env python3
"""Check reviewed shared terminology against the offline Lichess reference.

This detects drift, not translation quality. Review new equivalent concepts and
upstream updates manually; never fetch or change translations during a build.
"""
from __future__ import annotations

import argparse
import copy
import difflib
import json
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from check_localization import ARGUMENT, LOCALES, catalogs, check as check_localization, unique_object


def check(root: Path) -> list[str]:
    try:
        reference = _read_reference(root)
        data = catalogs(root)
        if not re.fullmatch(r'[0-9a-f]{40}', reference['revision']):
            return ['Lichess reference must pin a full commit SHA']
        if set(reference['locale_mapping']) != set(LOCALES):
            return ['Lichess reference must cover every supported locale']
        if not reference['entries']:
            return ['Lichess reference is empty']
        errors = []
        for key, entry in reference['entries'].items():
            if not entry['upstream_key'] or set(entry['upstream']) != set(LOCALES):
                errors.append(f'{key}: missing upstream key or locale')
                continue
            if set(entry['adaptations']) - set(LOCALES):
                errors.append(f'{key}: unknown adaptation locale')
            for locale in LOCALES:
                expected = entry['upstream'][locale]
                adaptation = entry['adaptations'].get(locale)
                if adaptation is not None:
                    if not adaptation['reason'].strip():
                        errors.append(f'{locale}.{key}: adaptation needs a reason')
                    expected = adaptation['value']
                if not isinstance(expected, str) or not expected.strip():
                    errors.append(f'{locale}.{key}: missing translation or documented fallback')
                elif data[locale].get(key) != expected:
                    errors.append(f'{locale}.{key}: differs from reviewed Lichess terminology')
        return errors
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as error:
        return [f'Invalid terminology reference: {error}']


def _read_reference(root: Path):
    return json.loads((root / 'docs/lichess-terminology.json').read_text(),
                      object_pairs_hook=unique_object)


def _git_blob(repo: Path, revision: str, path: str | None = None) -> str:
    if not re.fullmatch(r'[0-9a-f]{40}', revision):
        raise ValueError('Source revisions must be full commit SHAs')
    env = {**os.environ, 'GIT_NO_LAZY_FETCH': '1', 'GIT_NO_REPLACE_OBJECTS': '1',
           'GIT_TERMINAL_PROMPT': '0', 'GIT_CONFIG_NOSYSTEM': '1',
           'GIT_CONFIG_GLOBAL': os.devnull}
    command = ['git', '--no-replace-objects', '-c', 'protocol.allow=never',
               '-C', str(repo), 'cat-file']
    try:
        result = subprocess.run(
            command + (['blob', f'{revision}:{path}'] if path else ['-t', revision]),
            capture_output=True, encoding="utf-8", check=True, env=env,
        ).stdout
    except subprocess.CalledProcessError as error:
        raise ValueError(f'Local pinned source unavailable: {revision}:{path or "commit"}') from error
    if path is None and result.strip() != 'commit':
        raise ValueError(f'Source pin is not a commit: {revision}')
    return result


def _placeholders(metadata):
    return {name: {'type': value.get('type', 'String'),
                   **{k: v for k, v in value.items() if k not in ('type', 'description', 'example')}}
            for name, value in metadata.get('placeholders', {}).items()}


def propose_refresh(root: Path, mobile_repo: Path, *, revision: str | None = None,
                    website_repo: Path | None = None,
                    website_revision: str | None = None):
    """Return a complete proposal, never write catalogs or fetch source objects.

    Changed formatted messages require manual ICU review. Keeping the exact
    already-reviewed formatted value avoids maintaining another ICU parser.
    """
    problems = check(root) + check_localization(root, check_csv=False)
    if problems:
        raise ValueError('\n'.join(problems))
    reference = _read_reference(root)
    proposed = copy.deepcopy(reference)
    before = catalogs(root)
    after = copy.deepcopy(before)
    app_pin = reference['revision'] if revision is None else revision
    sources = {'app': (mobile_repo, reference, app_pin)}
    if any(e.get('source') == 'website' for e in reference['entries'].values()):
        if website_repo is None:
            raise ValueError('Website mappings require a local pinned website repository')
        config = reference['website_reference']
        website_pin = config['revision'] if website_revision is None else website_revision
        sources['website'] = (website_repo, config, website_pin)
    elif website_revision is not None:
        raise ValueError('No website mappings exist in this channel')
    for name, (repo, config, pin) in sources.items():
        if set(config['locale_mapping']) != set(LOCALES):
            raise ValueError(f'{name}: every supported locale needs an explicit mapping')
        _git_blob(repo, pin)
    cache = {}

    def source_catalog(name, locale, module):
        repo, config, pin = sources[name]
        if name == 'website' and (not isinstance(module, str) or
                                  not re.fullmatch(r'[A-Za-z0-9_-]+', module)):
            raise ValueError('Website mappings require an explicit module')
        template = (config['english_source_path'] if name == 'website' and locale == 'en'
                    else config['catalog_path'])
        path = template.format(locale=config['locale_mapping'][locale], module=module)
        if (name, path) not in cache:
            text = _git_blob(repo, pin, path)
            if name == 'app':
                cache[name, path] = json.loads(text, object_pairs_hook=unique_object)
            else:
                data = {}
                for item in ET.fromstring(text):
                    key = item.attrib.get('name')
                    if key in data:
                        raise ValueError(f'{path}: duplicate XML key {key}')
                    # Keep module/XML context explicit; never flatten plurals or markup.
                    data[key] = item.text if item.tag == 'string' and not len(item) else item
                cache[name, path] = data
        return cache[name, path]

    changes, fallbacks = [], []
    for key, entry in reference['entries'].items():
        name, module = entry.get('source', 'app'), entry.get('module')
        if name not in sources:
            raise ValueError(f'{key}: unsupported or unavailable source {name}')
        english = source_catalog(name, 'en', module)
        upstream_key = entry['upstream_key']
        if upstream_key not in english:
            raise ValueError(f'{name}.{key}: upstream English key is missing')
        expected = _placeholders(before['en'].get('@' + key, {}))
        if name == 'app' and _placeholders(english.get('@' + upstream_key, {})) != expected:
            raise ValueError(f'{key}: upstream placeholder types/formats differ from the app contract')
        for locale in LOCALES:
            value = source_catalog(name, locale, module).get(upstream_key)
            old = entry['upstream'][locale]
            adaptation = entry['adaptations'].get(locale)
            if value is None:
                if old is not None or adaptation is None:
                    raise ValueError(f'{locale}.{key}: upstream key is missing without a reviewed fallback')
                fallbacks.append({'key': key, 'locale': locale, 'reason': adaptation['reason']})
            elif not isinstance(value, str) or not value.strip():
                raise ValueError(f'{locale}.{key}: expected a nonempty plain string, not XML plural/markup')
            else:
                if set(ARGUMENT.findall(value)) != set(expected):
                    raise ValueError(f'{locale}.{key}: upstream placeholders differ from the app contract')
                if value != old and any(c in (value + (old or '')) for c in '{}'):
                    raise ValueError(f'{locale}.{key}: changed formatted message requires manual ICU review')
            effective = adaptation['value'] if adaptation is not None else value
            proposed['entries'][key]['upstream'][locale] = value
            after[locale][key] = effective
            if value != old or effective != before[locale][key]:
                changes.append({'key': key, 'locale': locale, 'source': name,
                                'upstream_key': upstream_key, 'module': module,
                                'upstream_before': old, 'upstream_after': value,
                                'catalog_before': before[locale][key], 'catalog_after': effective,
                                'retained_adaptation': adaptation})
    proposed['revision'] = sources['app'][2]
    if 'website' in sources:
        proposed['website_reference']['revision'] = sources['website'][2]
    objects = [('docs/lichess-terminology.json', reference, proposed)]
    objects += [(f'lib/l10n/app_{locale}.arb', before[locale], after[locale]) for locale in LOCALES]
    patch = ''
    for path, original, updated in objects:
        if original != updated:
            patch += ''.join(difflib.unified_diff(
                (root / path).read_text().splitlines(True),
                (json.dumps(updated, ensure_ascii=False, indent=2) + '\n').splitlines(True),
                fromfile='a/' + path, tofile='b/' + path,
            ))
    return patch, {'requires_review': True,
                   'sources': {name: {'url': config['source'], 'revision': pin}
                               for name, (_, config, pin) in sources.items()},
                   'mapped_keys': len(reference['entries']), 'changes': changes,
                   'reviewed_missing_translations': fallbacks,
                   'adaptations': 'Preserved verbatim; review overlays even when source wording changes.'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--propose-refresh', action='store_true')
    parser.add_argument('--mobile-repo', type=Path)
    parser.add_argument('--website-repo', type=Path)
    parser.add_argument('--revision')
    parser.add_argument('--website-revision')
    args = parser.parse_args()
    if args.propose_refresh:
        if args.mobile_repo is None:
            parser.error('--propose-refresh requires --mobile-repo')
        try:
            patch, report = propose_refresh(
                args.root, args.mobile_repo, revision=args.revision,
                website_repo=args.website_repo, website_revision=args.website_revision,
            )
        except (OSError, ValueError, KeyError, TypeError, AttributeError, ET.ParseError) as error:
            print(json.dumps({'error': str(error)}, ensure_ascii=False), file=sys.stderr)
            return 1
        # Emit nothing until the complete selection passes validation.
        print(json.dumps(report, ensure_ascii=False, indent=2), file=sys.stderr)
        sys.stdout.write(patch)
        return 0
    if any(value is not None for value in
           (args.mobile_repo, args.website_repo, args.revision, args.website_revision)):
        parser.error('Source arguments require --propose-refresh')
    problems = check(args.root)
    if problems:
        print('\n'.join(problems), file=sys.stderr)
        return 1
    print('Reviewed Lichess terminology matches all 10 catalogs.')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
