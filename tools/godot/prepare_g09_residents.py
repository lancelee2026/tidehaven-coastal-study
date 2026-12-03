"""Trim the licensed Rocketbox-derived GLBs to the outfits and clips used by Tidehaven."""
import argparse
import hashlib
import json
from pathlib import Path
import struct

AVATARS = {'mei_casual': 'cafe_keeper', 'luca_smart': 'grocery_keeper', 'ethan_casual': 'bay_fisher'}
OUTFIT = {'Body', 'Hair', 'Outfit_original', 'Skin_original', 'Shoes'}
CLIPS = {'Idle', 'Walk', 'Talk', 'Wave', 'Drink'}
CLIP_BUNDLES = {'cafe_keeper': {'Think'}}
REVISION = '2fd9ec82fbe1613d40ae38aadcca3f410725f740'


def bake(source: bytes, extra_clips=()) -> bytes:
    magic, version, _, json_size, json_type = struct.unpack_from('<4sIIII', source)
    assert (magic, version, json_type) == (b'glTF', 2, 0x4e4f534a)
    model = json.loads(source[20:20 + json_size])
    binary = source[28 + json_size:]
    indices = {key: {} for key in ('meshes', 'materials', 'textures', 'images', 'accessors', 'bufferViews')}
    compact = bytearray()
    new = {key: [] for key in indices}

    def include(kind, old):
        if old in indices[kind]:
            return indices[kind][old]
        value = model[kind][old].copy()
        index = len(new[kind])
        indices[kind][old] = index
        new[kind].append(value)
        if kind == 'bufferViews':
            assert value['buffer'] == 0
            offset = value.get('byteOffset', 0)
            value['byteOffset'] = len(compact)
            compact.extend(binary[offset:offset + value['byteLength']])
            compact.extend(b'\0' * (-len(compact) % 4))
        elif kind in ('images', 'accessors'):
            assert 'sparse' not in value
            if 'bufferView' in value:
                value['bufferView'] = include('bufferViews', value['bufferView'])
        elif kind == 'textures':
            for texture in [value, *value.get('extensions', {}).values()]:
                if 'source' in texture:
                    texture['source'] = include('images', texture['source'])
        elif kind == 'materials':
            remap_material(value)
        else:
            value.pop('weights', None)
            value.pop('extras', None)
            for primitive in value['primitives']:
                primitive.pop('targets', None)
                primitive['indices'] = include('accessors', primitive['indices'])
                primitive['material'] = include('materials', primitive['material'])
                for name, accessor in primitive['attributes'].items():
                    primitive['attributes'][name] = include('accessors', accessor)
        return index

    def remap_material(values):
        for key, item in values.items():
            if isinstance(item, dict):
                if key.endswith('Texture') and 'index' in item:
                    item['index'] = include('textures', item['index'])
                else:
                    remap_material(item)

    for node in model['nodes']:
        if 'mesh' not in node:
            continue
        if node.get('name') in OUTFIT:
            node['mesh'] = include('meshes', node['mesh'])
            node.pop('weights', None)
        else:
            node.pop('mesh')
            node.pop('skin', None)
    for skin in model['skins']:
        skin['inverseBindMatrices'] = include('accessors', skin['inverseBindMatrices'])
    model['animations'] = [clip for clip in model['animations'] if clip['name'] in CLIPS.union(extra_clips)]
    for clip in model['animations']:
        channels = [c for c in clip['channels'] if c['target']['path'] != 'weights']
        samplers = []
        for channel in channels:
            sampler = clip['samplers'][channel['sampler']].copy()
            sampler['input'] = include('accessors', sampler['input'])
            sampler['output'] = include('accessors', sampler['output'])
            channel['sampler'] = len(samplers)
            samplers.append(sampler)
        clip.update(channels=channels, samplers=samplers)
    model.update(new)
    model['buffers'] = [{'byteLength': len(compact)}]
    encoded = json.dumps(model, separators=(',', ':')).encode()
    encoded += b' ' * (-len(encoded) % 4)
    return (struct.pack('<4sIIII', b'glTF', 2, 28 + len(encoded) + len(compact), len(encoded), 0x4e4f534a)
            + encoded + struct.pack('<II', len(compact), 0x004e4942) + compact)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source_dir', type=Path)
    parser.add_argument('output_dir', type=Path)
    args = parser.parse_args()
    args.output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for name, key in AVATARS.items():
        source = (args.source_dir / (name + '.glb')).read_bytes()
        result = bake(source, CLIP_BUNDLES.get(key, ()))
        (args.output_dir / (key + '.glb')).write_bytes(result)
        manifest[key] = {'source': f'https://github.com/memoriesrohit/avatar-studio/blob/{REVISION}/models/{name}.glb',
                         'sourceSHA256': hashlib.sha256(source).hexdigest(),
                         'runtimeSHA256': hashlib.sha256(result).hexdigest(), 'bytes': len(result)}
    (args.output_dir / 'sources.json').write_text(json.dumps(manifest, indent=2) + '\n')


if __name__ == '__main__':
    main()
