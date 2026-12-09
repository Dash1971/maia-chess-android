import struct
import tempfile
import unittest
from pathlib import Path
import zipfile

from verify_native_build_ids import has_build_id, verify


def elf(bits=64, note=True, section=False, owner=b'GNU\0', kind=3):
    data = bytearray(256)
    data[:6] = b'\x7fELF' + bytes([2 if bits == 64 else 1, 1])
    descriptor = b'x' * 20
    contents = struct.pack('<III', len(owner), len(descriptor), kind)
    contents += owner + b'\0' * (-len(owner) % 4) + descriptor
    if bits == 64:
        struct.pack_into('<QQ', data, 32, 0 if section else 64, 64 if section else 0)
        struct.pack_into('<HHHH', data, 54, 56, int(note and not section), 64, int(note and section))
        if section:
            struct.pack_into('<I', data, 68, 7)
            struct.pack_into('<QQ', data, 88, 160, len(contents))
        else:
            struct.pack_into('<I', data, 64, 4)
            struct.pack_into('<Q', data, 72, 160)
            struct.pack_into('<Q', data, 96, len(contents))
    else:
        struct.pack_into('<II', data, 28, 0 if section else 52, 52 if section else 0)
        struct.pack_into('<HHHH', data, 42, 32, int(note and not section), 40, int(note and section))
        if section:
            struct.pack_into('<I', data, 56, 7)
            struct.pack_into('<II', data, 68, 160, len(contents))
        else:
            struct.pack_into('<II', data, 52, 4, 160)
            struct.pack_into('<I', data, 68, len(contents))
    data[160:160 + len(contents)] = contents
    return bytes(data)


class NativeBuildIdTest(unittest.TestCase):
    def test_build_ids_in_both_elf_classes_and_note_tables(self):
        for bits in (32, 64):
            for section in (False, True):
                with self.subTest(bits=bits, section=section):
                    self.assertTrue(has_build_id(elf(bits, section=section)))
                    self.assertFalse(has_build_id(elf(bits, note=False, section=section)))

    def test_other_notes_and_plain_string_are_allowed(self):
        self.assertFalse(has_build_id(elf(owner=b'Android\0')))
        self.assertFalse(has_build_id(elf(kind=1)))
        self.assertFalse(has_build_id(elf(note=False) + b'.note.gnu.build-id'))

    def test_malformed_elf_fails_closed(self):
        for data in (b'not ELF', elf()[:40], elf()[:80], elf()[:170]):
            with self.subTest(size=len(data)), self.assertRaises(ValueError):
                has_build_id(data)

    def test_apk_policy_checks_rebuilt_libraries_and_all_abis(self):
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / 'test.apk'
            for name in ('libdartjni.so', 'libmultistockfish_chess.so',
                         'libmultistockfish_light.so', 'libmultistockfish_variant.so'):
                for abi, bits in (('armeabi-v7a', 32), ('arm64-v8a', 64), ('x86_64', 64)):
                    entry = f'lib/{abi}/{name}'
                    with zipfile.ZipFile(apk, 'w') as archive:
                        archive.writestr(entry, elf(bits))
                    with self.subTest(entry=entry), self.assertRaisesRegex(ValueError, name):
                        verify(apk)
            with zipfile.ZipFile(apk, 'w') as archive:
                archive.writestr('lib/arm64-v8a/libdartjni.so', elf(note=False))
                archive.writestr('lib/arm64-v8a/libflutter.so', elf())
            self.assertEqual(verify(apk), ['lib/arm64-v8a/libdartjni.so'])

    def test_missing_libraries_fails(self):
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / 'empty.apk'
            with zipfile.ZipFile(apk, 'w'):
                pass
            with self.assertRaisesRegex(ValueError, 'No rebuilt'):
                verify(apk)


if __name__ == '__main__':
    unittest.main()
