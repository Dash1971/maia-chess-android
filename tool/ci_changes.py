"""Choose lightweight documentation checks without skipping required CI status."""
import argparse
import json
import os
from pathlib import Path, PurePosixPath
import re
import subprocess


ROOT = Path(__file__).resolve().parents[1]
ROOT_DOCUMENTS = {
    'README.md', 'CONTRIBUTING.md', 'SECURITY.md', 'PRIVACY.md',
    'REPRODUCIBLE_BUILDS.md', 'MODEL_PROVENANCE.md',
}
SHA = re.compile(r'[0-9a-f]{40}')


def documentation_path(name):
    path = PurePosixPath(name)
    if path.is_absolute() or '..' in path.parts or path.name == 'AGENTS.md':
        return False
    return name in ROOT_DOCUMENTS or (
        name.startswith('docs/') and name.endswith('.md'))


def git(root, *args):
    return subprocess.check_output(
        ['git', '-C', str(root), *args], stderr=subprocess.PIPE, timeout=30)


def ensure_commit(root, sha):
    if not SHA.fullmatch(sha or '') or sha == '0' * 40:
        raise ValueError('Missing or invalid comparison commit')
    try:
        git(root, 'cat-file', '-e', sha + '^{commit}')
    except subprocess.CalledProcessError:
        # A multi-commit push may start before checkout's shallow history.
        git(root, 'fetch', '--no-tags', '--depth=1', 'origin', sha)
        git(root, 'cat-file', '-e', sha + '^{commit}')


def classify(root, event_name, event, head):
    result = {'docs_only': False, 'reason': 'Full checks are the default'}
    if event_name not in ('pull_request', 'push'):
        result['reason'] = 'Manual and other events always run full checks'
        return result
    try:
        if event_name == 'pull_request':
            pr = event['pull_request']
            base = pr['base']['sha']
            pr_head = pr['head']['sha']
        else:
            base = event['before']
            if event['after'] != head:
                raise ValueError('Push source differs from checkout source')
        ensure_commit(root, base)
        ensure_commit(root, head)
        if git(root, 'rev-parse', 'HEAD').decode().strip() != head:
            raise ValueError('Checked-out source differs from event source')
        if event_name == 'pull_request':
            # Compare the integrated PR, not an outdated feature branch against
            # newer main. Both parents must match GitHub's event before skipping.
            parents = git(root, 'show', '-s', '--format=%P', head).decode().split()
            if parents != [base, pr_head]:
                raise ValueError('Cannot establish the pull-request merge parents')
        raw = git(root, 'diff', '--raw', '-z', '--no-renames', base, head, '--')
        fields = raw.split(b'\0')
        if fields[-1] != b'' or (len(fields) - 1) % 2:
            raise ValueError('Incomplete changed-file list')
        paths = []
        plain_files = True
        for i in range(0, len(fields) - 1, 2):
            metadata = fields[i].split()
            if len(metadata) != 5 or not metadata[0].startswith(b':'):
                raise ValueError('Unexpected changed-file metadata')
            plain_files &= all(mode in (b'000000', b'100644')
                               for mode in (metadata[0][1:], metadata[1]))
            paths.append(os.fsdecode(fields[i + 1]))
        result.update(base=base, head=head, files=paths)
        result['docs_only'] = bool(paths) and plain_files and all(
            documentation_path(name) for name in paths)
        if result['docs_only']:
            pubspec = git(root, 'show', head + ':pubspec.yaml').decode()
            # A future app may bundle an otherwise allowlisted document or
            # directory. Conservative text matching also catches YAML aliases'
            # definitions; escaped paths require full checks rather than guessing.
            for name in paths:
                candidates = [name] + [str(parent) + '/' for parent in
                                       PurePosixPath(name).parents if str(parent) != '.']
                if '\\' in pubspec or any(value in pubspec for value in candidates):
                    result['docs_only'] = False
        result['reason'] = ('Only allowlisted Markdown documentation changed'
                            if result['docs_only'] else
                            'Code, app inputs, tooling, other files or no changes')
    except (KeyError, TypeError, ValueError, OSError,
            subprocess.SubprocessError) as error:
        result['docs_only'] = False
        result['reason'] = 'Cannot verify a docs-only change: ' + str(error)
    return result


def checks_pass(docs_only, classification, documentation, app_tests,
                *, event_name='pull_request'):
    if event_name not in ('pull_request', 'push') and docs_only != 'false':
        return False
    return (docs_only in ('true', 'false')
            and classification == documentation == 'success'
            and (app_tests == 'success'
                 or (docs_only == 'true' and app_tests == 'skipped')))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('mode', choices=('classify', 'gate'))
    args = parser.parse_args()
    if args.mode == 'gate':
        passed = checks_pass(*(os.environ.get(name, '') for name in (
            'DOCS_ONLY', 'CLASSIFICATION_RESULT', 'DOCUMENTATION_RESULT',
            'APP_TESTS_RESULT')), event_name=os.environ.get('GITHUB_EVENT_NAME'))
        print('Required checks passed' if passed else 'Required checks failed or incomplete')
        return 0 if passed else 1
    try:
        event = json.loads(Path(os.environ['GITHUB_EVENT_PATH']).read_text())
        result = classify(ROOT, os.environ.get('GITHUB_EVENT_NAME'), event,
                          os.environ.get('GITHUB_SHA'))
    except (KeyError, ValueError, OSError) as error:
        result = {'docs_only': False, 'reason': 'Cannot read event: ' + str(error)}
    print(json.dumps(result, indent=2))
    with open(os.environ['GITHUB_OUTPUT'], 'a') as output:
        output.write('docs_only=' + str(result['docs_only']).lower() + '\n')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
