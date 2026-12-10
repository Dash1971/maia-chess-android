#!/usr/bin/env python3
"""Reject build IDs in JNI/Stockfish libraries compiled for release APKs."""
import argparse
from pathlib import Path
import struct
import zipfile


REBUILT_LIBRARIES = frozenset({
    'libdartjni.so', 'libmultistockfish_chess.so',
    'libmultistockfish_light.so', 'libmultistockfish_variant.so',
})


def has_build_id(data):
    def read(fmt, offset):
        if offset < 0 or offset + struct.calcsize(fmt) > len(data):
            raise ValueError('Truncated ELF metadata')
        return struct.unpack_from(fmt, data, offset)

    if len(data) < 16 or data[:4] != b'\x7fELF' or data[5] != 1:
        raise ValueError('Expected little-endian ELF')
    if data[4] == 2:
        phoff, shoff = read('<QQ', 32)
        phsize, phnum, shsize, shnum = read('<HHHH', 54)
        tables = [(phoff, phsize, phnum, 56, 0, 4, '<QQ', 8, 32),
                  (shoff, shsize, shnum, 64, 4, 7, '<QQ', 24, 32)]
    elif data[4] == 1:
        phoff, shoff = read('<II', 28)
        phsize, phnum, shsize, shnum = read('<HHHH', 42)
        tables = [(phoff, phsize, phnum, 32, 0, 4, '<II', 4, 16),
                  (shoff, shsize, shnum, 40, 4, 7, '<II', 16, 20)]
    else:
        raise ValueError('Unsupported ELF class')
    ranges = set()
    for offset, size, count, minimum, type_at, note_type, fmt, start_at, size_at in tables:
        if count and (size < minimum or offset + size * count > len(data)):
            raise ValueError('Truncated ELF header table')
        for index in range(count):
            header = offset + size * index
            if read('<I', header + type_at)[0] == note_type:
                scalar = fmt[:2]
                start = read(scalar, header + start_at)[0]
                length = read(scalar, header + size_at)[0]
                if start + length > len(data):
                    raise ValueError('Truncated ELF note segment')
                ranges.add((start, start + length))
    for start, end in ranges:
        while start < end:
            if not any(data[start:end]):
                break
            if start + 12 > end:
                raise ValueError('Truncated ELF note header')
            namesz, descsz, kind = read('<III', start)
            name_at = start + 12
            desc_at = name_at + ((namesz + 3) & ~3)
            next_at = desc_at + ((descsz + 3) & ~3)
            if next_at > end:
                raise ValueError('Truncated ELF note contents')
            if kind == 3 and data[name_at:name_at + namesz] == b'GNU\0':
                return True
            start = next_at
    return False


def verify(apk_path):
    checked = []
    with zipfile.ZipFile(apk_path) as apk:
        for name in apk.namelist():
            parts = name.split('/')
            if len(parts) != 3 or parts[0] != 'lib' or parts[2] not in REBUILT_LIBRARIES:
                continue
            if has_build_id(apk.read(name)):
                raise ValueError(f'{name} contains a GNU build ID; restore --build-id=none '
                                 'in the project CMake configuration and rebuild both APKs')
            checked.append(name)
    if not checked:
        raise ValueError('No rebuilt native libraries found in APK')
    return sorted(checked)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk', type=Path)
    args = parser.parse_args()
    try:
        print(f'Native build-ID policy passed: {len(verify(args.apk))} libraries')
    except (ValueError, zipfile.BadZipFile) as error:
        parser.exit(1, str(error) + '\n')
