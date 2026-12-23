"""Small package fixtures for compare-packages.py. No SDK installation needed."""
import io
from pathlib import Path
import runpy
import tarfile
import tempfile
import unittest
import zipfile


compare = runpy.run_path(str(Path(__file__).with_name('compare-packages.py')))


def binary(flags, needs=(), imports=(), exports=()):
    return {'elf': {'Machine': 'ARM', 'Flags': flags, 'NEEDED': needs,
                    'imports': [name + ' FUNC GLOBAL DEFAULT' for name in imports],
                    'exports': [name + ' FUNC GLOBAL DEFAULT' for name in exports]}}


class PackageComparison(unittest.TestCase):
    def test_arm_ranges(self):
        markers = {1: 't', 3: 'd', 4: 'a'}
        left = (b'12345', markers, {'f'})
        right = (b'XY3ZW', markers, {'f'})
        result = compare['compare_layouts'](left, right)
        self.assertEqual(result['changed_bytes'], {'t': 1, 'a': 1, 'd': 1, 'unmapped': 1})
        self.assertNotIn('changed_bytes', compare['compare_layouts'](left, (b'12345', {}, set())))

    def test_section_bounds(self):
        listing = '  [ 2] .text PROGBITS 00001000 000002 000003 00 AX 0 0 8'
        self.assertEqual(compare['sections'](b'01234', listing)['.text'], ('2', 4096, b'234'))
        with self.assertRaises(ValueError):
            compare['sections'](b'0123', listing)

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def test_installer_permissions(self):
        def package(mode):
            contents = io.BytesIO()
            with tarfile.open(fileobj=contents, mode='w:gz') as archive:
                item = tarfile.TarInfo('imageformats/libkobalt.so')
                item.mode = mode
                archive.addfile(item)
            path = self.root / 'reader.zip'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('.kobo/Kobo.tgz', contents.getvalue())
            return compare['inventory'](path, 'unused', [])

        member = '.kobo/Kobo.tgz/imageformats/libkobalt.so'
        diff = compare['changes'](package(0o755)[member], package(0o644)[member])
        self.assertEqual(diff, {'mode': ['0o755', '0o644']})

    def test_bad_manifest(self):
        path = self.root / 'reader.zip'
        with zipfile.ZipFile(path, 'w') as archive:
            archive.writestr('.adds/kobalt/releases/current/manifest.json', '{"files":{}}')
            archive.writestr('.adds/kobalt/releases/current/package/reader', b'missing')
        with self.assertRaisesRegex(ValueError, 'incorrect Kobo payload manifest'):
            compare['inventory'](path, 'unused', [])

    def test_missing_manifest(self):
        path = self.root / 'reader.zip'
        with zipfile.ZipFile(path, 'w') as archive:
            archive.writestr('.adds/kobalt/releases/current/package/reader', b'unlisted')
        with self.assertRaisesRegex(ValueError, 'missing Kobo payload manifest'):
            compare['inventory'](path, 'unused', [])

    def test_wrong_architecture(self):
        elf = {'Machine': 'Advanced Micro Devices X86-64', 'Flags': '0x0'}
        with self.assertRaisesRegex(ValueError, 'Expected an ARM binary'):
            compare['float_abi'](elf)

    def test_runtime_resolution(self):
        hard, soft = '0x5000400', '0x5000200'
        sdks = {'hard': self.root, 'softfp': self.root}
        records = {
            'bin/app': binary(hard, ['liba.so'], ['foo', 'foo@V2', 'foo@V3']),
            'lib/liba.so': binary(hard, ['libb.so']),
            'lib/libb.so': binary(hard, ['liba.so'], exports=['foo@@V2']),
            'other/lib/libb.so': binary(soft, exports=['foo@@V3']),
        }
        issues = compare['unresolved'](records, sdks, 'unused')
        self.assertEqual(issues, {'bin/app': {'libraries': [], 'symbols': ['foo@V3']}})
        del records['lib/libb.so']
        self.assertEqual(compare['unresolved'](records, sdks, 'unused')['bin/app']['libraries'], ['libb.so'])


if __name__ == '__main__':
    unittest.main()
