#!/usr/bin/env python3
"""Compare two local device packages without executing or installing their contents."""
import argparse
from functools import lru_cache
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile
import zipfile


def sections(data, listing):
    result = {}
    for index, name, address, offset, size in re.findall(
            r'\[\s*(\d+)\]\s+(\.text|\.rodata)\s+PROGBITS\s+(\w+)\s+(\w+)\s+(\w+)', listing):
        start, length = int(offset, 16), int(size, 16)
        if start + length > len(data) or name in result:
            raise ValueError(f'Invalid {name} section')
        result[name] = (index, int(address, 16), data[start:start + length])
    return result


def arm_layout(binary, packaged, readelf):
    listing = subprocess.check_output([readelf, '-W', '-S', '-s', str(binary)],
                                      env={**os.environ, 'LC_ALL': 'C'}, text=True, errors='replace')
    index, base, code = sections(binary.read_bytes(), listing)['.text']
    if packaged.get('Machine') != 'ARM' or hashlib.sha256(code).hexdigest() != packaged.get('.text'):
        raise ValueError(f'{binary}: .text does not match packaged ARM executable')
    markers = {}
    functions = set()
    for line in listing.splitlines():
        fields = line.split()
        if len(fields) < 8 or fields[6] != index or not fields[0].endswith(':'):
            continue
        _, value, size, kind, _, _, _, name = fields[:8]
        offset = int(value, 16) - base
        if kind == 'FUNC':
            functions.add((offset, int(size), name))
        if re.fullmatch(r'\$[atd](?:\..*)?', name):
            if not 0 <= offset <= len(code) or markers.setdefault(offset, name[1]) != name[1]:
                raise ValueError(f'{binary}: invalid ARM mapping at {offset}')
    if not markers or not functions:
        raise ValueError(f'{binary}: supply an unstripped ELF with ARM mapping symbols')
    return code, markers, functions


def compare_layouts(before, after):
    left, markers, functions = before
    right, other, symbols = after
    result = {'functions_match': functions == symbols,
              'mapping_matches': len(left) == len(right) and markers == other}
    if result['mapping_matches']:
        changes = {'a': 0, 't': 0, 'd': 0, 'unmapped': 0}
        offsets = sorted(set(markers) | {0, len(left)})
        for start, end in zip(offsets, offsets[1:]):
            a, b = left[start:end], right[start:end]
            if a != b:
                changes[markers.get(start, 'unmapped')] += sum(x != y for x, y in zip(a, b))
        result['changed_bytes'] = changes
    return result


def elf_info(data, readelf):
    with tempfile.NamedTemporaryFile() as binary:
        binary.write(data)
        binary.flush()
        text = subprocess.check_output(
            [readelf, '-W', '-h', '-l', '-d', '-A', '-S', '--dyn-syms', '-n', binary.name],
            env={**os.environ, 'LC_ALL': 'C'}, text=True, errors='replace')
    info = {name: hashlib.sha256(content).hexdigest()
            for name, (_, _, content) in sections(data, text).items()}
    for key in ('Class', 'Data', 'Type', 'Machine', 'Flags', 'Tag_CPU_arch',
                'Tag_FP_arch', 'Tag_ABI_VFP_args', 'Tag_Advanced_SIMD_arch', 'Build ID'):
        match = re.search(r'^\s*' + key + r':\s*(.+)$', text, re.M)
        if match:
            info[key] = match[1]
    info['interpreter'] = re.findall(r'Requesting program interpreter: ([^\]]+)', text)
    for tag in ('NEEDED', 'SONAME', 'RPATH', 'RUNPATH'):
        info[tag] = re.findall(r'\(' + tag + r'\).*?\[([^\]]*)\]', text)
    imports, exports = set(), set()
    for line in text.splitlines():
        fields = line.split()
        if len(fields) < 8 or not re.fullmatch(r'\d+:', fields[0]):
            continue
        _, _, size, kind, binding, visibility, section, name = fields[:8]
        if binding == 'LOCAL':
            continue
        symbol = f'{name} {kind} {binding} {visibility}'
        if kind in ('OBJECT', 'TLS') and section != 'UND':
            symbol += ' ' + size
        (imports if section == 'UND' else exports).add(symbol)
    info['imports'] = sorted(imports)
    info['exports'] = sorted(exports)
    if not info.get('Machine') or not (imports or exports):
        raise ValueError('Cannot identify the ELF architecture and dynamic symbols')
    return info


def members(path):
    with zipfile.ZipFile(path) as archive:
        for member in archive.infolist():
            data = archive.read(member)
            name = member.filename
            yield name, data, {'mode': oct(member.external_attr >> 16)}
            if name in ('.kobo/Kobo.tgz', '.kobo/KoboRoot.tgz'):
                with tarfile.open(fileobj=io.BytesIO(data), mode='r:gz') as inner:
                    for item in inner:
                        content = inner.extractfile(item).read() if item.isfile() else b''
                        yield name + '/' + item.name, content, {
                            'mode': oct(item.mode), 'owner': [item.uid, item.gid],
                            'type': item.type.decode(), 'link': item.linkname}


def inventory(path, readelf, forbidden):
    result = {}
    for name, data, metadata in members(path):
        if name in result:
            raise ValueError(f'{path}: duplicate member {name}')
        record = dict(metadata, size=len(data), sha256=hashlib.sha256(data).hexdigest())
        if data.startswith(b'\x7fELF'):
            elf = elf_info(data, readelf)
            if path.suffix == '.apk':
                if elf['Machine'] != 'AArch64' or not name.startswith('lib/arm64-v8a/'):
                    raise ValueError(f'{path}: unexpected APK binary: {name}')
            else:
                float_abi(elf)
            record['elf'] = elf
        leaks = [prefix for prefix in forbidden if os.fsencode(prefix) in data]
        if leaks:
            record['host_paths'] = leaks
        result[name] = record
    current = '.adds/kobalt/releases/current/'
    if any(name.startswith(current + 'package/') for name in result) and current + 'manifest.json' not in result:
        raise ValueError(f'{path}: missing Kobo payload manifest')
    if current + 'manifest.json' in result:
        with zipfile.ZipFile(path) as archive:
            manifest = json.loads(archive.read(current + 'manifest.json'))
        prefix = current + 'package/'
        actual = {name[len(prefix):]: {'size': record['size'], 'sha256': record['sha256']}
                  for name, record in result.items() if name.startswith(prefix) and not name.endswith('/')}
        if actual != manifest.pop('files'):
            raise ValueError(f'{path}: incorrect Kobo payload manifest')
        result[current + 'manifest.json']['release'] = manifest
    return result


def float_abi(elf):
    flags = int(elf['Flags'].split(',')[0], 16)
    if elf['Machine'] != 'ARM' or flags & 0x600 not in (0x200, 0x400):
        raise ValueError(f'Expected an ARM binary with float ABI flags, got {elf["Machine"]} {elf["Flags"]}')
    return 'hard' if flags & 0x400 else 'softfp'


def provided_symbols(elf):
    for symbol in elf['exports']:
        name, _, _, visibility, *_ = symbol.split()
        if visibility not in ('DEFAULT', 'PROTECTED'):
            continue
        yield name.replace('@@', '@')
        if '@@' in name:
            yield name.split('@')[0]


@lru_cache(maxsize=128)
def sdk_library(path, readelf):
    return elf_info(path.read_bytes(), readelf)


def unresolved(records, sdks, readelf):
    """Resolve strong imports against each ELF's dependency closure in its own ABI."""
    libraries = {}
    for name, record in records.items():
        if 'elf' in record and Path(name).parent.name in ('lib', 'lib-armhf'):
            key = float_abi(record['elf']), Path(name).name
            if key in libraries:
                raise ValueError(f'Ambiguous packaged library: {key}')
            libraries[key] = record['elf']

    issues = {}
    for name, record in records.items():
        if 'elf' not in record:
            continue
        elf = record['elf']
        abi = float_abi(elf)
        sdk = sdks[abi]
        if not sdk:
            raise ValueError(f'Missing {abi} SDK for {name}')
        available = set(provided_symbols(elf))
        pending = list(elf['NEEDED'])
        visited = set()
        missing = []
        while pending:
            soname = pending.pop()
            if soname in visited:
                continue
            visited.add(soname)
            if '/' in soname:
                raise ValueError(f'Unexpected dependency path: {soname}')
            provider = libraries.get((abi, soname))
            if not provider:
                for directory in ('qt/lib', 'runtime/lib', 'openssl/lib', 'sysroot/lib',
                                  'sysroot/usr/lib', 'sysroot/usr/local/lib'):
                    path = sdk / directory / soname
                    if path.is_file() and sdk.resolve() in path.resolve().parents:
                        provider = sdk_library(path.resolve(), readelf)
                        break
            if not provider:
                missing.append(soname)
                continue
            if float_abi(provider) != abi:
                raise ValueError(f'Wrong float ABI for {soname} imported by {name}')
            available.update(provided_symbols(provider))
            pending.extend(provider['NEEDED'])
        required = {sym.split()[0] for sym in elf['imports'] if sym.split()[2] != 'WEAK'}
        if missing or required - available:
            issues[name] = {'libraries': sorted(missing), 'symbols': sorted(required - available)}
    return issues


def changes(before, after):
    diff = {}
    for key in sorted(before.keys() | after.keys()):
        old, new = before.get(key), after.get(key)
        if old == new:
            continue
        if key in ('imports', 'exports'):
            diff[key] = {'removed': sorted(set(old) - set(new)), 'added': sorted(set(new) - set(old))}
        elif key == 'elf' and old and new:
            diff[key] = changes(old, new)
        else:
            diff[key] = [old, new]
    return diff


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reference', type=Path)
    parser.add_argument('candidate', type=Path)
    parser.add_argument('--readelf', default='readelf')
    parser.add_argument('--hard-sdk', type=Path)
    parser.add_argument('--softfp-sdk', type=Path)
    parser.add_argument('--reject-path', action='append', default=[])
    parser.add_argument('--arm-text', nargs=3, action='append', default=[],
                        metavar=('MEMBER', 'REFERENCE_ELF', 'CANDIDATE_ELF'),
                        help='compare ARM mapping symbols using matching unstripped reader files')
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    before, after = [inventory(path, args.readelf, args.reject_path)
                     for path in (args.reference, args.candidate)]
    report = {'removed': sorted(before.keys() - after.keys()), 'added': sorted(after.keys() - before.keys()),
              'changed': {}, 'identical': {}, 'host_paths': {}, 'unresolved': {}}
    sdks = {'hard': args.hard_sdk, 'softfp': args.softfp_sdk}
    for side, records in [('reference', before), ('candidate', after)]:
        if any(sdks.values()):
            issues = unresolved(records, sdks, args.readelf)
            if issues:
                report['unresolved'][side] = issues
        for name, entry in records.items():
            if 'host_paths' in entry:
                report['host_paths'][side + ':' + name] = entry['host_paths']
    for name in sorted(before.keys() & after.keys()):
        diff = changes(before[name], after[name])
        if diff:
            report['changed'][name] = diff
        else:
            report['identical'][name] = before[name]['sha256']
    for name, left, right in args.arm_text:
        layouts = [arm_layout(Path(path), records[name]['elf'], args.readelf)
                   for path, records in ((left, before), (right, after))]
        report.setdefault('arm_text', {})[name] = compare_layouts(*layouts)
    args.report.write_text(json.dumps(report, indent=2, sort_keys=True) + '\n')
    print(', '.join(f'{len(entries)} {key}' for key, entries in report.items()))
    # Any difference requires an explanation. The report alone cannot certify ABI compatibility.
    return int(any(value for key, value in report.items() if key not in ('identical', 'arm_text')))


if __name__ == '__main__':
    raise SystemExit(main())
