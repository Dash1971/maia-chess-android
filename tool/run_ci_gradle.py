#!/usr/bin/env python3
"""Bounded CI retries for confirmed Gradle HTTP 429 dependency failures only."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import sys
import time


def is_rate_limited(text):
    failure = text.rsplit('FAILURE: Build failed', 1)
    return (len(failure) == 2 and
            re.search(r'Received status code 429\b', failure[1]) is not None and
            re.search(r'Could not (?:resolve|GET|HEAD|download|get resource)', failure[1]) is not None)


def run(command, directory, execute=None, sleep=time.sleep):
    directory.mkdir(parents=True, exist_ok=True)
    rows = []
    for attempt in range(1, 4):
        log = directory / f'attempt-{attempt}.log'
        if execute is None:
            with log.open('w') as output:
                process = subprocess.Popen(command, stdout=subprocess.PIPE,
                                           stderr=subprocess.STDOUT, text=True)
                for line in process.stdout:
                    output.write(line)
                    print(line, end='', flush=True)
                code = process.wait()
        else:
            code, text = execute(command)
            log.write_text(text)
        retry = code != 0 and is_rate_limited(log.read_text()) and attempt < 3
        delay = 30 * 2 ** (attempt - 1) if retry else 0
        rows.append({'attempt': attempt, 'exitCode': code,
                     'log': log.name, 'retry429': retry, 'delaySeconds': delay})
        (directory / 'result.json').write_text(json.dumps(
            {'command': command, 'attempts': rows, 'exitCode': code}, indent=2) + '\n')
        if not retry:
            return code
        print(f'Gradle dependency HTTP 429; retrying unchanged command in {delay}s.', flush=True)
        sleep(delay)
    raise AssertionError('Unreachable')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ['--'] else args.command
    parser.error('A command is required') if not command else None
    sys.exit(run(command, args.output))
