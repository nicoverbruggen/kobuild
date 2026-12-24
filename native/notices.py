"""Collect release notices without repacking any SDK or source archive."""
import argparse
from collections import defaultdict
import hashlib
import io
import json
from pathlib import Path
import subprocess
import tarfile

from release import HERE, sha

HOSTS = ('Darwin-arm64', 'Linux-aarch64', 'Linux-x86_64')
TARGETS = ('qt5', 'qt6', 'kindle', 'kindle-softfp', 'pocketbook', 'pocketbook-armhf')
GCC_FILES = ('COPYING3', 'COPYING.RUNTIME', 'ct-ng.config', 'compiler-version.txt', 'manifest.json')
ROCKCHIP = 'opt/pocketbook-rk/arm-buildroot-linux-gnueabihf/sysroot'
ROOT = HERE.parent

# Keep the original file contents. Never extract a container path onto the host.
COLLECT = r'''
set -euo pipefail
cd /
files=(usr/share/common-licenses/* usr/share/doc/*/copyright)
case "$1" in
    kindle|kindle-softfp|pocketbook)
        family=${1%-softfp}
        files+=(usr/src/kobuild/"$family"/gcc-runtime/{COPYING3,COPYING.RUNTIME,ct-ng.config,compiler-version.txt,manifest.json}) ;;
    pocketbook-armhf)
        while IFS= read -r -d '' path; do files+=("$path"); done < <(
            find "$2/usr" -type f \( -iname 'license*' -o -iname '*_license.txt' -o -iname '*-license.txt' -o -iname 'copying*' -o -iname 'copyright*' \) -print0
        ) ;;
esac
tar --hard-dereference -chf - "${files[@]}"
'''


def image_texts(engine, target, image):
    expected = subprocess.check_output(['bash', HERE / 'input.sh', 'image', target], text=True).strip()
    if image != expected:
        raise ValueError(f'{target} does not match the pinned image')
    platform = [] if target.startswith('qt') else ['--platform', 'linux/amd64']
    data = subprocess.check_output([engine, 'run', '--rm', '--pull=never', '--network', 'none',
                                    '--read-only', *platform, '--entrypoint', 'bash', image,
                                    '-c', COLLECT, 'bash', target, ROCKCHIP])
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        return {m.name: tar.extractfile(m).read() for m in tar if m.isfile()}


def check_host_sources(files, recipe):
    # Match the filename and digest from the same source_tree invocation.
    pins = {}
    for line in recipe.replace('\\\n', ' ').splitlines():
        if line.lstrip().startswith('source_tree '):
            _, name, _, url, digest = line.split()
            pins[name] = (url.rsplit('/', 1)[1], digest)
    for name in ('llvm', 'tar', 'qt'):
        filename, digest = pins[name]
        if digest not in files or files[digest].name != 'source-' + filename:
            raise ValueError(f'Unexpected or missing host source: {filename}')


def sources(assets):
    files = {sha(p): p for p in assets.glob('source-*')}
    for name in ('kindle/manifest.json', 'kindle/gcc-runtime-sources.json',
                 'nickel-qt6/source/source.json', 'nickel-qt6/sensors.json'):
        spec = json.loads((ROOT / name).read_text())
        for record in spec.get('archives', [spec]):
            if record.get('kind') != 'compiler' and record['sha256'] not in files:
                raise ValueError(f'Missing source for {record["url"]}')
    recipe = (ROOT / 'nickel-qt5/native/prepare.sh').read_text()
    check_host_sources(files, recipe)
    return files


def collect(assets, engine):
    files = sources(assets)
    records = defaultdict(list)
    index = []
    for digest, path in sorted(files.items(), key=lambda item: item[1].name):
        index.append(f'{digest}  {path.name}')
    llvm, = assets.glob('source-llvm-project-*')
    with tarfile.open(llvm, 'r|xz') as tar:
        wanted = {'clang/LICENSE.TXT', 'lld/LICENSE.TXT', 'llvm/LICENSE.TXT'}
        for member in tar:
            name = member.name.partition('/')[2]
            if name in wanted and member.isfile():
                records[tar.extractfile(member).read()].append(f'{llvm.name}/{member.name}')
                wanted.remove(name)
                if not wanted:
                    break
        if wanted:
            raise ValueError(f'Missing LLVM notices: {wanted}')
    index.append('')
    kits = [json.loads((assets / f'{host}-manifest.json').read_text()) for host in HOSTS]
    for target in TARGETS:
        revisions = {kit['components'][target]['revision'] for kit in kits}
        if len(revisions) != 1:
            raise ValueError(f'Host manifests disagree on {target}')
        image = revisions.pop()
        index.append(f'{target}  {image}')
        texts = image_texts(engine, target, image)
        if target in ('kindle', 'kindle-softfp', 'pocketbook'):
            base = f'usr/src/kobuild/{target.split("-")[0]}/gcc-runtime/'
            for name in GCC_FILES:
                if not texts.get(base + name):
                    raise ValueError(f'{target} is missing {name}')
            spec = json.loads(texts[base + 'manifest.json'])
            for item in spec['archives']:
                if item['sha256'] not in files:
                    raise ValueError(f'Missing source for {target}: {item["name"]}')
                index.append(f'{target}  {item["name"]}  ->  {files[item["sha256"]].name}')
        if target == 'pocketbook-armhf' and not any(p.startswith(ROCKCHIP + '/usr/share/licenses/') for p in texts):
            raise ValueError('Missing Rockchip sysroot notices')
        if not any(p.startswith('usr/share/doc/') for p in texts):
            raise ValueError(f'Missing {target} package notices')
        for path, data in sorted(texts.items()):
            records[data].append(f'{target} /{path}')
    return index, records


def write_notices(output, index, records):
    for data, paths in records.items():
        if b'\x00' in data:
            raise ValueError(f'Unexpected binary file: {paths[0]}')
        data.decode('utf-8')
    with output.open('xb') as f:
        f.write(b'Kobuild native SDK source files and third-party notices\n\n')
        f.write(b'See NOTICE for component origins. The source list gives SHA-256 digests and release filenames.\n'
                b'The image list identifies the inputs for the reader SDKs. Package notices cover the input\n'
                b'images and can include packages outside the SDKs. Identical texts appear once with all paths.\n\n')
        f.write(b'Use the Kobuild checkout for this release. The following paths are relative to its root.\n'
                b'LLVM, Clang, LLD and GNU tar: nickel-qt5/native/prepare.sh, llvm.sh and install.sh.\n'
                b'Qt 5 host generators: nickel-qt5/native/qt/CMakeLists.txt and nickel-qt5/native/traits.cmake.\n'
                b'Qt 6 host generators and Mac-specific edits: native/host.sh and native/rcc.\n'
                b'Kobo Qt 6.5.2: nickel-qt6/source/prepare.py applies both patches listed in source.json.\n'
                b'For Qt Sensors use nickel-qt6/build-sensors.sh. See native/prepare.sh for SDK header changes.\n'
                b'Kindle and PocketBook: kindle/, pocketbook/ and pocketbook-armhf/ contain the recipes.\n'
                b'GCC build metadata comes from each image. The Rockchip SDK uses a different toolchain.\n'
                b'For the vendor URL and checksum see pocketbook/prepare.sh.\n\n')
        f.write(('\n'.join(index) + '\n').encode())
        for data, paths in records.items():
            f.write(f'\n===== SHA-256 {hashlib.sha256(data).hexdigest()} =====\n'.encode())
            f.write(('\n'.join(paths) + '\n\n').encode())
            f.write(data + b'\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('assets', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    engine = subprocess.check_output(['bash', '-ec', 'source tools/engine.sh && container_engine'],
                                     cwd=ROOT, text=True).strip()
    write_notices(args.output, *collect(args.assets, engine))
