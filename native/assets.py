#!/usr/bin/env python3
"""Verify the tested host tars and lay out a flat GitHub Release directory."""
import argparse
import json
from pathlib import Path
import re
import shutil
import tarfile

from release import HERE, TARGETS, sha


def add_host(bundle, output, platform, version):
    prefix = platform + '-'
    with tarfile.open(bundle, 'r:') as tar:
        seen = set()
        for member in tar:
            if member.isdir() and member.name == '.':
                continue
            name = member.name.removeprefix('./')
            if not member.isfile() or name in seen or not re.fullmatch(
                    r'kobuild|install\.cmake|SHA256SUMS|manifest\.json|[a-z][a-z0-9.-]*\.tar\.xz', name):
                raise ValueError(f'Unexpected member in {bundle.name}: {member.name}')
            seen.add(name)
            if name in ('kobuild', 'install.cmake'):
                if tar.extractfile(member).read() != (HERE / name).read_bytes():
                    raise ValueError(f'Wrong installer in {bundle.name}: {name}')
                continue
            with tar.extractfile(member) as src, (output / (prefix + name)).open('xb') as dst:
                shutil.copyfileobj(src, dst)

    manifest = json.loads((output / (prefix + 'manifest.json')).read_text())
    if (manifest['schema'], manifest['platform'], manifest['version']) != (1, platform, version):
        raise ValueError(f'Unexpected SDK identity in {bundle.name}')
    parts = manifest['components']
    required = {'bin', 'host', 'tools-5.2.1', 'tools-6.5.2', 'tools-6.8.3'}
    for family, targets in TARGETS.items():
        required.update(targets)
        if not set(targets) <= set(manifest['families'][family]) <= parts.keys():
            raise ValueError(f'Invalid family: {family}')
    if not required <= parts.keys():
        raise ValueError(f'Missing components in {bundle.name}')
    expected = {'manifest.json', 'kobuild', 'install.cmake'} | {part + '.tar.xz' for part in parts}
    if seen != expected | {'SHA256SUMS'}:
        raise ValueError(f'Unexpected file list in {bundle.name}')
    sums = []
    for name in sorted(expected):
        path = output / (name if name in ('kobuild', 'install.cmake') else prefix + name)
        digest = sha(path)
        if name.endswith('.tar.xz'):
            record = parts[name.removesuffix('.tar.xz')]
            if digest != record['sha256'] or path.stat().st_size != record['bytes']:
                raise ValueError(f'Invalid archive: {name}')
        sums.append(f'{digest}  {name}\n')
    checksums = output / (prefix + 'SHA256SUMS')
    if checksums.read_text() != ''.join(sums):
        raise ValueError(f'Checksum mismatch in {bundle.name}')
    checksums.unlink()
    shutil.copyfile(bundle, output / bundle.name)
    return manifest['commit']


def prepare(build, output, version):
    output.mkdir()
    for path in (HERE / 'kobuild', HERE / 'install.cmake', HERE.parent / 'LICENSE', HERE.parent / 'NOTICE'):
        shutil.copy2(path, output)
    commits = {add_host(build / f'kobuild-{platform}.tar', output, platform, version)
               for platform in ('Linux-x86_64', 'Linux-aarch64', 'Darwin-arm64')}
    if len(commits) != 1 or commits.pop().endswith('-modified'):
        raise ValueError('Expected all SDKs from the same unmodified commit')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('build', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('version')
    args = parser.parse_args()
    prepare(args.build, args.output, args.version)
