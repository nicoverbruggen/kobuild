#!/usr/bin/env python3
"""Package prepared components. No registry access or upload."""
import argparse
from collections import defaultdict
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import stat
import subprocess
import tarfile

HERE = Path(__file__).resolve().parent
TARGETS = {
    'kobo': ['qt5', 'qt6'],
    'kobo-tests': [],
    'kindle': ['kindle', 'kindle-softfp'],
    'pocketbook': ['pocketbook', 'pocketbook-armhf'],
    'android': [],
}
GENERATORS = {'qt5': '5.2.1', 'qt6': '6.5.2'}


def sha(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def source_commit(root=HERE.parent):
    # The version alone does not identify a release that was replaced.
    def git(*args):
        return subprocess.check_output(['git', '-C', root, *args], text=True).strip()
    commit = git('rev-parse', 'HEAD')
    return commit + '-modified' if git('status', '--porcelain') else commit


def archive(output, name, files):
    path = output / (name + '.tar.xz')
    size = 0
    with tarfile.open(path, 'w:xz', format=tarfile.GNU_FORMAT, preset=6) as tar:
        for dest, source in sorted(files.items()):
            info = tarfile.TarInfo(dest)
            if isinstance(source, bytes):
                info.size = len(source)
                tar.addfile(info, io.BytesIO(source))
            elif source.is_symlink():
                info.type = tarfile.SYMTYPE
                info.linkname = str(source.readlink())
                info.mode = 0o777
                tar.addfile(info)
            elif source.is_dir():
                info.type = tarfile.DIRTYPE
                info.mode = 0o755
                tar.addfile(info)
            else:
                info.mode = stat.S_IMODE(source.stat().st_mode) & 0o777
                info.size = source.stat().st_size
                with source.open('rb') as stream:
                    tar.addfile(info, stream)
            size += info.size
    return dict(sha256=sha(path), bytes=path.stat().st_size, installed_bytes=size)


def bundle(folder, path):
    # Build headers from scratch. Filesystem metadata can include macOS xattrs.
    manifest = json.loads((folder / 'manifest.json').read_text())
    names = {'kobuild', 'install.cmake', 'manifest.json', 'SHA256SUMS'}
    for part in manifest['components']:
        if not re.fullmatch(r'[a-z][a-z0-9.-]*', part):
            raise ValueError(f'Unexpected component: {part}')
        names.add(part + '.tar.xz')
    with tarfile.open(path, 'x:', format=tarfile.USTAR_FORMAT) as tar:
        for name in sorted(names):
            source = folder / name
            if source.is_symlink() or not source.is_file():
                raise ValueError(f'Expected a regular file: {source}')
            info = tarfile.TarInfo(name)
            info.mode = 0o755 if name == 'kobuild' else 0o644
            info.size = source.stat().st_size
            with source.open('rb') as stream:
                tar.addfile(info, stream)


def package(root, output, version, commit):
    # Compare resolved links to the same physical root even under a symlinked TMPDIR.
    root = root.resolve()
    platform = (root / 'host/platform').read_text().strip()
    if not re.fullmatch(r'[0-9]+[.][0-9]+[.][0-9]+[-+.a-zA-Z0-9]*', version):
        raise ValueError('Expected a release version')
    output.mkdir()
    components = defaultdict(dict)
    revisions = {'host': 'LLVM 20.1.8', 'bin': version}
    families = {}
    for family, targets in TARGETS.items():
        required = ['bin']
        if family == 'kobo-tests':
            revisions[family] = (root / family / 'sdk-id').read_text().strip()
            required.append(family)
        if targets:
            required.append('host')
        for target in targets:
            qt = GENERATORS.get(target, '6.8.3')
            tools = 'tools-' + qt
            revisions[tools] = qt
            revisions[target] = (root / target / 'target-image').read_text().strip()
            required.extend([tools, target])
        families[family] = sorted(set(required))

    for name in ['build.sh', 'archive.sh', 'source.sh', 'check-kindle.sh', 'check-kobo.sh',
                 'package.cmake', 'android.sh', 'android-qt.cmake', 'android-qt.sha256',
                 '../android/manifest.json', '../nickel-qt5/native/check-relocations.sh',
                 'kobo-test', '../LICENSE', '../NOTICE']:
        components['bin']['bin/' + Path(name).name] = HERE / name

    # Group identical target data by the exact set of SDKs that needs it.
    # A Kindle install can then reuse Qt libraries with PocketBook later.
    copies = defaultdict(list)
    for name in sorted(revisions.keys() - {'bin'}):
        part = root / name
        if not (part / 'sdk-id').is_file():
            raise ValueError(f'Incomplete component {name}')
        for path in sorted(part.rglob('*')):
            dest = path.relative_to(root).as_posix()
            if path.is_symlink():
                if path.readlink().is_absolute() or root not in path.resolve(strict=True).parents:
                    raise ValueError(f'Invalid link: {path}')
            elif path.is_dir():
                if not any(path.iterdir()):
                    components[name][dest] = path
                continue
            elif not path.is_file():
                raise ValueError(f'Unexpected file: {path}')
            elif name in TARGETS['kobo'] + TARGETS['kindle'] + TARGETS['pocketbook']:
                copies[sha(path), stat.S_IMODE(path.stat().st_mode)].append((name, dest, path))
                continue
            components[name][dest] = path

    links = defaultdict(list)
    for (digest, mode), entries in copies.items():
        names = sorted({entry[0] for entry in entries})
        if len(entries) == 1:
            name, dest, path = entries[0]
            components[name][dest] = path
            continue
        consumers = [family for family, targets in TARGETS.items() if set(names).intersection(targets)]
        group = 'shared-' + '-'.join(consumers)
        key = f'{group}/{digest}-{mode:o}'
        components[group][key] = entries[0][2]
        for name, dest, _ in entries:
            links[name].append(f'{key} {dest}\n')
        for family in consumers:
            if group not in families[family]:
                families[family].append(group)
    for name, pairs in links.items():
        components[name][name + '/shared-files'] = ''.join(sorted(pairs)).encode()

    manifest = dict(schema=1, version=version, commit=commit, platform=platform, families=families, components={})
    for name, files in sorted(components.items()):
        record = archive(output, name, files)
        record['revision'] = revisions.get(name, record['sha256'])
        manifest['components'][name] = record
        print(name, record['bytes'], flush=True)
    for name in ('kobuild', 'install.cmake'):
        shutil.copy2(HERE / name, output)
    (output / 'manifest.json').write_text(json.dumps(manifest, sort_keys=True, indent=2) + '\n')
    sums = ''.join(f'{sha(path)}  {path.name}\n' for path in sorted(output.iterdir()) if not path.name.startswith('.'))
    (output / 'SHA256SUMS').write_text(sums)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('components', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('version')
    parser.add_argument('--bundle', type=Path, help='Also write the host tar')
    args = parser.parse_args()
    package(args.components, args.output, args.version, source_commit())
    if args.bundle:
        bundle(args.output, args.bundle)
