"""Create an exact-build delta manifest from independently obtained cooked assets.

This developer tool requires bsdiff4. The public manifest contains placeholders
for copying bytes from the installed game and literal bytes introduced by the mod.
"""

import argparse
import base64
import bz2
import hashlib
import json
from pathlib import Path

import bsdiff4


def sha256_file(path):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    return digest.hexdigest()


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def signed_offset(data):
    value = int.from_bytes(data, 'little')
    magnitude = value & ((1 << 63) - 1)
    return -magnitude if value >> 63 else magnitude


def operations(source, target):
    patch = bsdiff4.diff(source, target)
    if patch[:8] != b'BSDIFF40':
        raise ValueError('Unexpected bsdiff format')
    ctrl_size = signed_offset(patch[8:16])
    diff_size = signed_offset(patch[16:24])
    new_size = signed_offset(patch[24:32])
    if new_size != len(target):
        raise ValueError('Unexpected target size')
    control = bz2.decompress(patch[32:32 + ctrl_size])
    delta = bz2.decompress(patch[32 + ctrl_size:32 + ctrl_size + diff_size])
    extra = bz2.decompress(patch[32 + ctrl_size + diff_size:])
    result = []
    rebuilt = bytearray()

    def copy(offset, length):
        if length == 0:
            return
        rebuilt.extend(source[offset:offset + length])
        if result and result[-1][0] == 'copy' and result[-1][1] + result[-1][2] == offset:
            result[-1][2] += length
        else:
            result.append(['copy', offset, length])

    def insert(data):
        if not data:
            return
        rebuilt.extend(data)
        if result and result[-1][0] == 'insert':
            result[-1][1].extend(data)
        else:
            result.append(['insert', bytearray(data)])

    old_pos = new_pos = diff_pos = extra_pos = 0
    for cursor in range(0, len(control), 24):
        diff_count, extra_count, seek = (
            signed_offset(control[cursor + i:cursor + i + 8]) for i in (0, 8, 16)
        )
        if diff_count < 0 or extra_count < 0:
            raise ValueError('Invalid bsdiff control record')
        i = 0
        while i < diff_count:
            unchanged = 0 <= old_pos + i < len(source) and target[new_pos + i] == source[old_pos + i]
            run = i + 1
            while run < diff_count:
                same = 0 <= old_pos + run < len(source) and target[new_pos + run] == source[old_pos + run]
                if same != unchanged:
                    break
                run += 1
            if unchanged:
                copy(old_pos + i, run - i)
            else:
                insert(target[new_pos + i:new_pos + run])
            i = run
        # Check the bsdiff diff stream and literal stream against the target.
        for i in range(diff_count):
            original = source[old_pos + i] if 0 <= old_pos + i < len(source) else 0
            if (original + delta[diff_pos + i]) % 256 != target[new_pos + i]:
                raise ValueError('Invalid bsdiff difference')
        new_pos += diff_count
        old_pos += diff_count
        diff_pos += diff_count
        literal = extra[extra_pos:extra_pos + extra_count]
        if literal != target[new_pos:new_pos + extra_count]:
            raise ValueError('Invalid bsdiff literal')
        insert(literal)
        new_pos += extra_count
        extra_pos += extra_count
        old_pos += seek
    if new_pos != len(target) or diff_pos != len(delta) or extra_pos != len(extra) or rebuilt != target:
        raise ValueError('Delta reconstruction failed')
    return [[op[0], base64.b64encode(op[1]).decode('ascii')] if op[0] == 'insert' else op for op in result]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-tree', required=True, type=Path)
    parser.add_argument('--modified-tree', required=True, type=Path)
    parser.add_argument('--base-pak', required=True, type=Path)
    parser.add_argument('--output-pak', required=True, type=Path)
    parser.add_argument('--build-id', required=True)
    parser.add_argument('--manifest', required=True, type=Path)
    args = parser.parse_args()
    manifest = {
        'schema_version': 1,
        'steam_app_id': 2331130,
        'steam_build_id': args.build_id,
        'base_pak_name': args.base_pak.name,
        'base_pak_sha256': sha256_file(args.base_pak),
        'output_pak_name': args.output_pak.name,
        'output_pak_sha256': sha256_file(args.output_pak),
        'patches': [],
    }
    for target_path in sorted(args.modified_tree.rglob('*')):
        if not target_path.is_file():
            continue
        relative = target_path.relative_to(args.modified_tree)
        source = (args.source_tree / relative).read_bytes()
        target = target_path.read_bytes()
        ops = operations(source, target)
        manifest['patches'].append({
            'path': relative.as_posix(),
            'source_sha256': sha256(source),
            'target_sha256': sha256(target),
            'source_size': len(source),
            'target_size': len(target),
            'ops': ops,
        })
        literal_size = sum(len(base64.b64decode(op[1])) for op in ops if op[0] == 'insert')
        print(f'{relative.as_posix()}: {len(ops)} operations, {literal_size} literal bytes')
    args.manifest.write_text(json.dumps(manifest, indent=2) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
