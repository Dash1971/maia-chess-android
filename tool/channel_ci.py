#!/usr/bin/env python3
"""Resolve manual unsigned-build inputs before provisioning or building."""
import os
from pathlib import Path

from channel_build import CHANNELS, validate_version


def resolve(requested, ref, name=None, number=None):
    if requested == 'auto':
        if ref == 'refs/heads/main':
            requested = 'stable'
        elif ref == 'refs/heads/preview':
            requested = 'preview'
        else:
            raise ValueError('Choose a channel explicitly for a qualification branch/tag.')
    if requested not in CHANNELS:
        raise ValueError('Unknown CI channel.')
    validate_version(requested, name or None, number or None)
    return requested


if __name__ == '__main__':
    channel = resolve(os.environ.get('REQUESTED_CHANNEL', 'auto'), os.environ['GITHUB_REF'],
                      os.environ.get('CHANNEL_BUILD_NAME'), os.environ.get('CHANNEL_BUILD_NUMBER'))
    with Path(os.environ['GITHUB_ENV']).open('a') as output:
        output.write('BUILD_CHANNEL=' + channel + '\n')
        output.write('CHANNEL_ARTIFACT_SUFFIX=' + ('' if channel == 'stable' else '-' + channel) + '\n')
    print('Unsigned build channel: ' + channel)
