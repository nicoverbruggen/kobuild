"""Exercise the local installer with small fixture archives and no network."""
import hashlib
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest

import assets
import notices
import release


class ReleaseTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.parts = self.root / 'parts'
        self.home = self.root / 'home'
        self.current = self.home / 'current'
        self.output = self.root / 'release'
        for part in ('host', 'tools-5.2.1', 'tools-6.5.2', 'tools-6.8.3', 'kobo-tests',
                     *sum(release.TARGETS.values(), [])):
            folder = self.parts / part
            folder.mkdir(parents=True)
            (folder / 'sdk-id').write_text(part)
            (folder / 'links').touch()
            (folder / 'target-image').write_text('test-' + part)
        (self.parts / 'host/platform').write_text(os.uname().sysname + '-' + os.uname().machine)
        for target in ('kindle', 'pocketbook-armhf'):
            folder = self.parts / target
            (folder / 'library').write_text('common')
            (folder / 'host').symlink_to('../tools-6.8.3')
            (folder / 'links').write_text('host -> ../tools-6.8.3\n')
        (self.parts / 'qt5/doc').mkdir()
        (self.parts / 'qt5/alias').symlink_to('doc')
        (self.parts / 'qt5/links').write_text('alias -> doc\n')
        release.package(self.parts, self.output, '2.0.0', 'abc123')

    def run_cli(self, *args, success=True, pin=''):
        result = subprocess.run([self.output / 'kobuild', *args], text=True,
                                env={**os.environ, 'KOBUILD_HOME': str(self.home),
                                     'KOBUILD_RELEASE': str(self.output), 'KOBUILD_MANIFEST_SHA256': pin},
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertEqual(result.returncode == 0, success, result.stdout)
        return result.stdout

    def host_bundles(self, corrupt=False, version='2.0.0', commits=('abc123',) * 3):
        for host, commit in zip(('Linux-x86_64', 'Linux-aarch64', 'Darwin-arm64'), commits):
            (self.parts / 'host/platform').write_text(host)
            folder = self.root / host
            release.package(self.parts, folder, version, commit)
            if corrupt and host == 'Darwin-arm64':
                (folder / 'host.tar.xz').write_bytes(b'bad')
            release.bundle(folder, self.root / f'kobuild-{host}.tar')

    def test_bundle_omits_host_metadata(self):
        first = self.root / 'first.tar'
        second = self.root / 'second.tar'
        release.bundle(self.output, first)
        for name in ('.DS_Store', '._kobuild', 'unrelated'):
            (self.output / name).write_text('private')
        launcher = self.output / 'kobuild'
        launcher.chmod(0o600)
        os.utime(launcher, (12345, 12345))
        release.bundle(self.output, second)
        self.assertEqual(first.read_bytes(), second.read_bytes())
        with tarfile.open(first) as tar:
            self.assertEqual(tar.getmember('kobuild').mode, 0o755)
            for info in tar:
                self.assertFalse(info.pax_headers)
                self.assertTrue(info.isfile())
                self.assertEqual((info.uid, info.gid, info.mtime), (0, 0, 0))
                self.assertEqual((info.uname, info.gname), ('', ''))
                if info.name != 'kobuild':
                    self.assertEqual(info.mode, 0o644)

    def test_host_sources_must_match_their_own_pins(self):
        names = ('qt', 'tar', 'llvm')
        recipe = ''.join(f'source_tree {n} local https://example.invalid/{n}.xz hash-{n}\n' for n in names)
        files = {f'hash-{n}': Path(f'source-{n}.xz') for n in names}
        notices.check_host_sources(files, recipe)
        files['hash-tar'] = files.pop('hash-qt')
        with self.assertRaisesRegex(ValueError, 'host source'):
            notices.check_host_sources(files, recipe)

    def test_notice_supplement(self):
        path = self.root / 'SDK-NOTICES.txt'
        with self.assertRaises(ValueError):
            notices.write_notices(path, [], {b'bad\0': ['binary']})
        self.assertFalse(path.exists())
        text = b'Verbatim license text.\n'
        notices.write_notices(path, ['source-example'], {text: ['first', 'second']})
        data = path.read_bytes()
        self.assertEqual(data.count(text), 1)
        self.assertIn(b'first\nsecond\n\n' + text, data)
        self.assertIn(hashlib.sha256(text).hexdigest().encode(), data)
        with self.assertRaises(FileExistsError):
            notices.write_notices(path, [], {})

    def test_reject_unpinned_notice_input(self):
        with self.assertRaisesRegex(ValueError, 'pinned image'):
            notices.image_texts('unused', 'qt5', 'wrong-image')

    def test_release_assets(self):
        self.host_bundles()
        self.output = self.root / 'downloads'
        assets.prepare(self.root, self.output, '2.0.0')
        host = os.uname().sysname + '-' + os.uname().machine
        for platform in ('Linux-x86_64', 'Linux-aarch64', 'Darwin-arm64'):
            self.assertTrue((self.output / f'{platform}-manifest.json').is_file())
            self.assertTrue((self.output / f'kobuild-{platform}.tar').is_file())
        if host in ('Linux-x86_64', 'Linux-aarch64', 'Darwin-arm64'):
            manifest = self.output / f'{host}-manifest.json'
            pin = hashlib.sha256(manifest.read_bytes()).hexdigest()
            self.run_cli('install', 'kindle', pin=pin)
            self.assertEqual((self.current / 'host/platform').read_text(), host)
            self.assertFalse((self.current / 'qt5').exists())
            self.assertIn('fetched 0 component bytes', self.run_cli('update', pin=pin))

    def test_release_rejects_mixed_versions_and_corruption(self):
        self.host_bundles(corrupt=True)
        with self.assertRaisesRegex(ValueError, 'identity'):
            assets.prepare(self.root, self.root / 'wrong-version', '2.0.1')
        with self.assertRaisesRegex(ValueError, 'Invalid archive'):
            assets.prepare(self.root, self.root / 'corrupt', '2.0.0')

    def test_release_rejects_mixed_commits(self):
        self.host_bundles(commits=('abc123', 'abc123', 'def456'))
        with self.assertRaisesRegex(ValueError, 'same unmodified commit'):
            assets.prepare(self.root, self.root / 'mixed', '2.0.0')

    def test_release_rejects_modified_sources(self):
        self.host_bundles(commits=('abc123-modified',) * 3)
        with self.assertRaisesRegex(ValueError, 'same unmodified commit'):
            assets.prepare(self.root, self.root / 'modified', '2.0.0')

    def test_source_commit(self):
        repo = self.root / 'repo'
        repo.mkdir()
        def git(*args):
            subprocess.run(['git', '-C', repo, '-c', 'user.name=test', '-c', 'user.email=test@example.invalid',
                            '-c', 'commit.gpgsign=false', *args], check=True, stdout=subprocess.DEVNULL)
        git('init', '-q')
        (repo / 'recipe').write_text('one')
        git('add', 'recipe')
        git('commit', '-qm', 'test')
        commit = release.source_commit(repo)
        self.assertRegex(commit, '^[0-9a-f]{40}$')
        (repo / 'recipe').write_text('two')
        self.assertEqual(release.source_commit(repo), commit + '-modified')
        git('checkout', '-q', 'recipe')
        self.assertEqual(release.source_commit(repo), commit)
        (repo / 'untracked').touch()
        self.assertEqual(release.source_commit(repo), commit + '-modified')

    def test_select_and_relocate(self):
        self.run_cli('install', 'kindle')
        self.assertEqual((self.current / 'commit').read_text(), 'abc123\n')
        self.assertFalse((self.current / 'qt5').exists())
        self.assertFalse((self.current / 'pocketbook-armhf').exists())
        self.assertEqual((self.current / 'kindle/library').read_text(), 'common')
        self.assertIn('fetched 0 component bytes', self.run_cli('install', 'kindle'))
        self.run_cli('install', 'pocketbook')
        moved = self.root / 'moved'
        self.home.rename(moved)
        root = moved / 'current'
        self.assertTrue((root / 'kindle/library').samefile(root / 'pocketbook-armhf/library'))
        self.assertTrue((root / 'kindle/host').samefile(root / 'tools-6.8.3'))

    def test_reader_families_share_one_install(self):
        log = self.run_cli('install', 'kobo', 'kindle', 'pocketbook')
        self.assertEqual((self.current / 'families').read_text().splitlines(),
                         ['kindle', 'kobo', 'pocketbook'])
        for target in ('qt5', 'qt6', 'kindle', 'kindle-softfp', 'pocketbook', 'pocketbook-armhf'):
            self.assertEqual((self.current / target / 'sdk-id').read_text(), target)
        self.assertEqual(log.count('Fetching host '), 1)
        self.assertEqual(log.count('Fetching tools-6.8.3 '), 1)
        self.assertTrue((self.current / 'kindle/library').samefile(self.current / 'pocketbook-armhf/library'))

    def test_update(self):
        self.run_cli('install', '--all')
        original = self.current.resolve()
        (self.parts / 'kindle/sdk-id').write_text('changed')
        self.output = self.root / 'next'
        release.package(self.parts, self.output, '2.0.1', 'abc123')
        archive = self.output / 'kindle.tar.xz'
        data = archive.read_bytes()
        archive.write_bytes(b'bad')
        self.run_cli('update', success=False)
        self.assertEqual(self.current.resolve(), original)
        archive.write_bytes(data)
        # Simulate interruption just before the atomic symlink switch.
        (self.home / '.next').symlink_to('unfinished')
        self.run_cli('update', pin='0' * 64, success=False)
        self.assertEqual(self.current.resolve(), original)
        pin = hashlib.sha256((self.output / 'manifest.json').read_bytes()).hexdigest()
        self.assertIn(f'fetched {len(data)} component bytes', self.run_cli('update', pin=pin))
        self.assertEqual((self.current / 'kindle/sdk-id').read_text(), 'changed')

    def test_reproducible(self):
        second = self.root / 'second'
        (self.parts / 'kindle/library').touch()
        release.package(self.parts, second, '2.0.0', 'abc123')
        self.assertEqual((self.output / 'SHA256SUMS').read_bytes(), (second / 'SHA256SUMS').read_bytes())

    def test_symlinked_component_root(self):
        alias = self.root / 'alias'
        alias.symlink_to(self.parts, target_is_directory=True)
        other = self.root / 'other'
        release.package(alias, other, '2.0.0', 'abc123')
        self.assertEqual((self.output / 'SHA256SUMS').read_bytes(), (other / 'SHA256SUMS').read_bytes())
        (self.parts / 'qt5/outside').symlink_to('../../release')
        with self.assertRaisesRegex(ValueError, 'Invalid link'):
            release.package(alias, self.root / 'invalid', '2.0.0', 'abc123')

    def test_different_modes_are_not_shared(self):
        (self.parts / 'kindle/library').chmod(0o444)
        self.output = self.root / 'modes'
        release.package(self.parts, self.output, '2.0.1', 'abc123')
        self.run_cli('install', 'kindle', 'pocketbook')
        first = self.current / 'kindle/library'
        second = self.current / 'pocketbook-armhf/library'
        self.assertFalse(first.samefile(second))
        self.assertEqual(first.stat().st_mode & 0o777, 0o444)
        self.assertTrue(second.stat().st_mode & 0o200)

    def test_bad_cache_is_replaced(self):
        self.run_cli('install', 'android')
        archive, = (self.home / 'cache').glob('*.tar.xz')
        archive.write_bytes(b'corrupted')
        self.assertIn('Fetching bin', self.run_cli('update'))
        self.assertEqual(archive.read_bytes(), (self.output / 'bin.tar.xz').read_bytes())

    def test_optional_kobo_runtime(self):
        self.run_cli('prepare', 'android', success=False)
        self.run_cli('install', 'kobo')
        self.run_cli('prepare', 'android', success=False)
        self.assertFalse((self.current / 'kobo-tests').exists())
        self.assertTrue(os.access(self.current / 'bin/kobo-test', os.X_OK))
        log = self.run_cli('install', 'kobo-tests')
        self.assertEqual(log.count('Fetching '), 1)
        self.assertEqual((self.current / 'families').read_text(), 'kobo\nkobo-tests\n')
        self.run_cli('test', 'kindle', success=False)
        self.run_cli('test', 'qt5', '--invalid', success=False)

    def test_kindle_runtime_batch(self):
        self.run_cli('install', 'kindle')
        sdk = self.root / 'fixture'
        for folder in ('bin', 'lib', 'plugins/platforms'):
            (sdk / folder).mkdir(parents=True)
        for file in ('bin/kobalt', 'lib/libQt.so', 'plugins/platforms/platform.so'):
            (sdk / file).touch()
        (sdk / 'target').write_text('arm hard\n')
        tool = sdk / 'bin/llvm-readelf'
        tool.write_text("""#!/bin/bash
if [[ $1 == -lW ]]; then
    echo '[Requesting program interpreter: /lib/ld-linux-armhf.so.3]'
    exit
fi
[[ $* == '-h -d --version-info '* && $# == 6 ]] || exit 1
shift 3
for file in "$@"; do
    echo "File: $file"
    echo "Machine: ARM"
    if [[ $file == */libQt.so ]]; then
        echo "Flags: ${FLAGS:-0x5000400}"
    else
        echo 'Flags: 0x5000400'
    fi
    echo "Name: GLIBC_${GLIBC:-2.20}"
    echo "(NEEDED) Shared library: [${LIB:-libQt.so}]"
done
""")
        tool.chmod(0o755)
        for override in ({}, {'FLAGS': '0x5000200'}, {'GLIBC': '2.21'}, {'LIB': 'missing.so'}):
            with self.subTest(override=override):
                result = subprocess.run(['bash', self.current / 'bin/check-kindle.sh', sdk, sdk],
                                        env=dict(os.environ, KOBUILD_ARM_SDK=str(sdk), **override),
                                        capture_output=True, text=True)
                self.assertEqual(result.returncode == 0, not override, result.stderr)

    def test_kobo_test_jobs(self):
        self.run_cli('install', 'kobo')
        for name, body in [('cmake', 'exit 0'), ('ctest', 'echo "$@"')]:
            tool = self.root / name
            tool.write_text('#!/bin/sh\n' + body + '\n')
            tool.chmod(0o755)
        env = dict(os.environ, PATH=f"{self.root}:{os.environ['PATH']}",
                   KOBUILD_TEST_ACTION='run', KOBUILD_ARM_RUNNER='/unused')
        for build, tests, expected in [('8', '', 4), ('2', '', 2), ('8', '8', 8),
                                       ('', '1', 1), ('8', '0', None), ('', 'bad', None)]:
            with self.subTest(build=build, tests=tests):
                result = subprocess.run([self.current / 'bin/kobo-test', '--build', self.root],
                                        env=dict(env, CMAKE_BUILD_PARALLEL_LEVEL=build,
                                                 CTEST_PARALLEL_LEVEL=tests),
                                        capture_output=True, text=True)
                if expected is None:
                    self.assertEqual(result.returncode, 2)
                    self.assertIn('positive test job count', result.stderr)
                else:
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout.split()[-2:], ['-j', str(expected)])

    def test_android_target_check(self):
        self.run_cli('install', 'android')
        tool = self.current / 'bin/android-qt.cmake'
        target = self.root / 'qt'
        target.mkdir()
        result = subprocess.run(['cmake', f'-Dcheck={target}', '-P', tool], text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('kobuild prepare android', ' '.join(result.stdout.split()))

    def test_android_is_independent(self):
        self.run_cli('install', 'android')
        self.assertTrue((self.current / 'bin/android.sh').is_file())
        for name in ('manifest.json', 'android-qt.sha256', 'android-qt.cmake'):
            self.assertTrue((self.current / 'bin' / name).is_file())
        self.assertFalse((self.current / 'host').exists())
        self.run_cli('install', 'unknown', success=False)


if __name__ == '__main__':
    unittest.main()
