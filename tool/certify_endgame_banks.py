#!/usr/bin/env python3
"""Author offline banks using Lichess WDL certificates for legal child moves.

A move response certifies the position after that move, from its new side to
move. Each child is independently checked for legality/material/technique by
our Dart worker. This uses far fewer requests than querying every root again.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import datetime
import json
from pathlib import Path
import subprocess
import threading
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import urlopen


def normalized(fen):
    return ' '.join(fen.split()[:2]) + ' - - 0 1'


def mirror(fen):
    rows = []
    for row in fen.split()[0].split('/'):
        cells = []
        for c in row:
            cells.extend([''] * int(c) if c.isdigit() else [c])
        text, empty = '', 0
        for c in reversed(cells):
            if c:
                text += (str(empty) if empty else '') + c
                empty = 0
            else:
                empty += 1
        rows.append(text + (str(empty) if empty else ''))
    return '/'.join(rows) + ' ' + ' '.join(fen.split()[1:])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('candidates', type=Path)
    parser.add_argument('--cache', type=Path, required=True)
    parser.add_argument('--dart', required=True)
    parser.add_argument('--output', type=Path, default=Path('test/fixtures/endgames.json'))
    parser.add_argument('--generated-corpus', type=Path)
    args = parser.parse_args()
    cache = json.loads(args.cache.read_text()) if args.cache.exists() else {}
    initial = json.loads(args.output.read_text())['banks'] if args.output.exists() else {}
    candidates = json.loads(args.candidates.read_text())
    network, storage, worker_lock = threading.Lock(), threading.Lock(), threading.Lock()
    last = [0.0]
    worker = subprocess.Popen([args.dart, 'run', 'tool/validate_endgame_roots.dart'],
                              stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def save_cache():
        with storage:
            p = args.cache.with_suffix('.pending')
            p.write_text(json.dumps(dict(cache)) + '\n')
            p.replace(args.cache)

    def valid(key, phase, source, moves):
        with worker_lock:
            worker.stdin.write(json.dumps({'key': key, 'technique': phase, 'sourceFen': source, 'moves': moves}) + '\n')
            worker.stdin.flush()
            reply = worker.stdout.readline()
            if not reply:
                raise RuntimeError('Dart legality worker failed')
            return json.loads(reply)

    def response(fen):
        if fen not in cache:
            url = 'https://tablebase.lichess.ovh/standard?' + urlencode({'fen': fen})
            for attempt in range(8):
                try:
                    with network:
                        time.sleep(max(0, 1.2 - (time.monotonic() - last[0])))
                        last[0] = time.monotonic()
                    with urlopen(url, timeout=45) as r:
                        data = json.load(r)
                    cache[fen] = {'result': data['category'],
                        'verifiedOn': datetime.datetime.now(datetime.timezone.utc).date().isoformat(),
                        'moves': [{k: m[k] for k in ('uci', 'category', 'dtz', 'checkmate', 'stalemate')}
                                  for m in data['moves']]}
                    break
                except HTTPError as error:
                    if error.code != 429 or attempt == 7:
                        raise
                    with network:
                        last[0] = time.monotonic() + 30
                    print('Authoring rate limit: shared cooldown.', flush=True)
        return cache[fen]

    def bank(item):
        key, parents = item
        target = 12 if key.endswith('/bare') else 256
        wanted = 'draw' if key.startswith(('philidor/', 'pawnDraw/')) else 'win'
        accepted, seen = [], set()
        quotas = ({'single-pawn': 86, 'pawn-race': 85,
                   'passed-pawn' if key.startswith('pawnWin/') else 'pawn-defense': 85}
                  if key.startswith(('pawnWin/', 'pawnDraw/')) else
                  {'barrier': 128, 'rear-checks': 128} if key.startswith('philidor/') else {})
        counts = dict.fromkeys(quotas, 0)

        def add(row):
            fen = row['fen']
            canonical = min(fen, mirror(fen))
            phase = row['technique']
            if canonical in seen or (quotas and counts[phase] >= quotas[phase]):
                return
            seen.add(canonical)
            accepted.append(row)
            if quotas:
                counts[phase] += 1

        for row in initial.get(key, []):
            add(row)
        for parent in parents:
            if len(accepted) >= target:
                break
            phase = parent['technique']
            if quotas and counts[phase] >= quotas[phase]:
                continue
            parts = parent['fen'].split()
            parts[1] = 'b' if parts[1] == 'w' else 'w'
            source = ' '.join(parts)
            data = response(source)
            children = {m['uci']: m for m in data['moves']
                        if m['category'] == wanted and not m['checkmate'] and not m['stalemate']}
            legal = valid(key, phase, source, list(children))
            for fen, uci in legal.items():
                move = children[uci]
                add({'fen': fen, 'technique': phase, 'result': wanted,
                     'dtz': move['dtz'], 'terminal': False, 'mateInOne': False,
                     'hasMoves': True, 'verifiedOn': data['verifiedOn'],
                     'sourceFen': source, 'sourceMove': move['uci'],
                     'clockNormalization': 'Fresh start at halfmove 0; no invented prior moves.'})
                if len(accepted) >= target:
                    break
            print(f'{key}: {len(accepted)}/{target} certified bases', flush=True)
            save_cache()
        assert len(accepted) == target, (key, len(accepted), target)
        return key, accepted

    try:
        with ThreadPoolExecutor(max_workers=2) as pool:
            banks = dict(initial)
            banks.update(pool.map(bank, candidates.items()))
        if args.generated_corpus:
            corpus = json.loads(args.generated_corpus.read_text())
            records = []
            for kind, roots in corpus.items():
                for fen in roots:
                    data = response(fen)
                    records.append({'kind': kind, 'fen': fen, 'result': data['result'], 'verifiedOn': data['verifiedOn']})
                    assert data['result'] == 'win', (kind, fen, data['result'])
                print(f'{kind}: 32 generated roots independently verified as wins', flush=True)
                save_cache()
            Path('test/fixtures/endgame_generated_wdl.json').write_text(json.dumps(records, indent=2)+'\n')
        args.output.write_text(json.dumps({'version': 1,
            'source': 'https://github.com/lichess-org/lila-tablebase#http-api',
            'transformPolicy': 'File reflection and half-turn with color swap preserve WDL. All transformed roots pass host legality tests.',
            'banks': banks}, indent=2) + '\n')
        text = ["part of 'endgame_positions.dart';", '',
            '// Our authored starts; compact WDL certificates: test/fixtures/endgames.json.',
            '// No runtime tablebase calls or new model.',
            'const Map<String, List<String>> endgameSeeds = {']
        for key, rows in banks.items():
            text += [f"  '{key}': [", *[f"    '{r['fen']}'," for r in rows], '  ],']
        Path('lib/src/endgame_seeds.dart').write_text('\n'.join(text + ['};', '']))
    finally:
        save_cache()
        worker.stdin.close()
        worker.wait(timeout=10)


if __name__ == '__main__':
    main()
