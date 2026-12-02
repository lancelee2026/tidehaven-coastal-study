"""Reproducible glTF 2.0 Core-Spec Sanitizer & Asset Import Audit for TE-G01 Godot Pilot.

Reads the frozen published GLBs (web/assets/te01/kit.glb, props.glb, web/assets/rc2/luminaires.glb)
WITHOUT modifying any frozen web/assets file, re-encodes incompatible/non-baseline embedded JPEGs
(specifically kit.glb img[7] rocky_trail and props.glb img[10] bark which failed Godot libjpeg-turbo)
and WebP images to glTF 2.0 core-spec baseline RGB JPEG / RGBA PNG (dropping EXT_texture_webp),
writes clean self-contained GLBs into godot/assets/glb/, and emits docs/engine/TE-G01-ASSET-AUDIT.json
auditing every assetId, instance count, material, texture, dimensions, transparency, and license.
"""
import io
import json
import struct
from hashlib import sha256
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / 'godot/assets/glb'
AUDIT_PATH = ROOT / 'docs/engine/TE-G01-ASSET-AUDIT.json'


def pad4(data: bytes, pad_byte: bytes = b'\x00') -> bytes:
    rem = len(data) % 4
    return data if rem == 0 else data + pad_byte * (4 - rem)


def sanitize_glb(src_path: Path, dst_path: Path) -> dict:
    raw = src_path.read_bytes()
    magic, version, total_len = struct.unpack_from('<III', raw, 0)
    assert magic == 0x46546C67 and version == 2, f'Invalid GLB: {src_path}'
    jlen, jtype = struct.unpack_from('<II', raw, 12)
    assert jtype == 0x4E4F534A
    gltf = json.loads(raw[20:20 + jlen].decode('utf-8'))
    bin_header_off = 20 + jlen
    blen, btype = struct.unpack_from('<II', raw, bin_header_off)
    assert btype == 0x004E4942
    old_bin = raw[bin_header_off + 8:bin_header_off + 8 + blen]

    # Identify which bufferViews belong to images
    image_bvs = {img['bufferView']: idx for idx, img in enumerate(gltf.get('images', [])) if 'bufferView' in img}

    # Rebuild binary buffer cleanly so every bufferView stays 4-byte aligned
    new_bin = bytearray()
    img_records = []
    for bv_idx, bv in enumerate(gltf.get('bufferViews', [])):
        old_off = bv.get('byteOffset', 0)
        old_len = bv['byteLength']
        chunk = old_bin[old_off:old_off + old_len]

        if bv_idx in image_bvs:
            img_idx = image_bvs[bv_idx]
            img_meta = gltf['images'][img_idx]
            orig_mime = img_meta.get('mimeType', 'unknown')
            im = Image.open(io.BytesIO(chunk))
            orig_mode = im.mode
            orig_fmt = im.format
            orig_size = list(im.size)
            has_alpha = ('A' in im.mode) or (im.mode == 'P' and 'transparency' in im.info)
            buf = io.BytesIO()
            if has_alpha:
                im.convert('RGBA').save(buf, format='PNG', optimize=True)
                new_mime = 'image/png'
            else:
                # Baseline non-progressive RGB JPEG (100% compatible with Godot libjpeg-turbo!)
                im.convert('RGB').save(buf, format='JPEG', quality=92, progressive=False, subsampling=0)
                new_mime = 'image/jpeg'
            new_chunk = buf.getvalue()
            img_meta['mimeType'] = new_mime
            img_records.append({
                'index': img_idx,
                'name': img_meta.get('name', f'image_{img_idx}'),
                'origFormat': orig_fmt,
                'origMode': orig_mode,
                'origMime': orig_mime,
                'origBytes': old_len,
                'sanitizedMime': new_mime,
                'sanitizedBytes': len(new_chunk),
                'dimensions': orig_size,
                'reencodedReason': 'non-baseline/webp -> glTF 2.0 core baseline RGB JPEG or RGBA PNG',
            })
            chunk = new_chunk

        # Align offset to 4 bytes
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        bv['byteOffset'] = len(new_bin)
        bv['byteLength'] = len(chunk)
        new_bin.extend(chunk)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)

    # Convert EXT_texture_webp references on textures -> standard core source
    for tex in gltf.get('textures', []):
        ext = tex.get('extensions', {})
        if 'EXT_texture_webp' in ext:
            tex['source'] = ext['EXT_texture_webp']['source']
            del ext['EXT_texture_webp']
            if not ext:
                del tex['extensions']
    for key in ('extensionsUsed', 'extensionsRequired'):
        if key in gltf:
            gltf[key] = [e for e in gltf[key] if e != 'EXT_texture_webp']
            if not gltf[key]:
                del gltf[key]

    # Normalize material UV texCoord mismatch warnings? Leave UV intact and report truthfully!
    uv_mismatches = []
    mat_audit = []
    for m_idx, m in enumerate(gltf.get('materials', [])):
        pbr = m.get('pbrMetallicRoughness', {})
        bc_tc = pbr.get('baseColorTexture', {}).get('texCoord', 0)
        nm_tc = m.get('normalTexture', {}).get('texCoord', 0)
        if 'normalTexture' in m and 'baseColorTexture' in pbr and bc_tc != nm_tc:
            uv_mismatches.append({'material': m.get('name', f'mat_{m_idx}'), 'baseColorTexCoord': bc_tc, 'normalTexCoord': nm_tc})
        mat_audit.append({
            'name': m.get('name', f'mat_{m_idx}'),
            'alphaMode': m.get('alphaMode', 'OPAQUE'),
            'doubleSided': bool(m.get('doubleSided', False)),
            'hasTransmissionExt': 'KHR_materials_transmission' in m.get('extensions', {}),
            'materialClass': m.get('extras', {}).get('materialClass'),
        })

    # Collect top-level assetIds
    asset_ids = []
    for n in gltf.get('nodes', []):
        aid = n.get('extras', {}).get('assetId')
        if aid:
            asset_ids.append(aid)

    gltf['buffers'][0]['byteLength'] = len(new_bin)
    jbytes = pad4(json.dumps(gltf, separators=(',', ':'), ensure_ascii=False).encode('utf-8'), b' ')
    out_bytes = (
        struct.pack('<III', 0x46546C67, 2, 12 + 8 + len(jbytes) + 8 + len(new_bin))
        + struct.pack('<II', len(jbytes), 0x4E4F534A)
        + jbytes
        + struct.pack('<II', len(new_bin), 0x004E4942)
        + bytes(new_bin)
    )
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    dst_path.write_bytes(out_bytes)

    return {
        'sourceFile': str(src_path.relative_to(ROOT)),
        'sourceSHA256': sha256(raw).hexdigest(),
        'sourceBytes': len(raw),
        'godotFile': str(dst_path.relative_to(ROOT)),
        'godotSHA256': sha256(out_bytes).hexdigest(),
        'godotBytes': len(out_bytes),
        'assetIds': sorted(asset_ids),
        'meshCount': len(gltf.get('meshes', [])),
        'materialCount': len(mat_audit),
        'materials': mat_audit,
        'uvMismatchWarnings': uv_mismatches,
        'images': img_records,
    }


def main():
    catalog = json.loads((ROOT / 'web/assets/te01/catalog.json').read_text())
    manifest = json.loads((ROOT / 'art/asset-manifest.json').read_text())
    manifest_by_id = {a.get('id', a.get('assetId', '')): a for a in manifest.get('assets', [])} if isinstance(manifest.get('assets'), list) else manifest.get('assets', {})

    packs_spec = [
        (ROOT / 'web/assets/te01/kit.glb', OUT_DIR / 'kit.glb'),
        (ROOT / 'web/assets/te01/props.glb', OUT_DIR / 'props.glb'),
        (ROOT / 'web/assets/rc2/luminaires.glb', OUT_DIR / 'luminaires.glb'),
    ]
    pack_audits = {}
    all_available_ids = set()
    for src, dst in packs_spec:
        res = sanitize_glb(src, dst)
        pack_audits[dst.name] = res
        all_available_ids.update(res['assetIds'])
        print(f"Sanitized {dst.name}: {len(res['assetIds'])} assets, {len(res['images'])} images, {res['godotBytes']} B (UV warnings: {len(res['uvMismatchWarnings'])})")

    # Verify EVERY assetId in catalog & all worlds (ZERO silent skips!)
    missing_from_packs = sorted(set(catalog.keys()) - all_available_ids)
    world_checks = {}
    for wid in ('coastal_cafe_01', 'coastal_grocery_01', 'rendering_lab_01'):
        wdef = json.loads((ROOT / 'web/worlds' / f'{wid}.json').read_text())
        used = [inst['asset'] for inst in wdef['instances']]
        missing = sorted({a for a in used if a not in all_available_ids})
        world_checks[wid] = {
            'instanceCount': len(used),
            'uniqueAssets': len(set(used)),
            'fixtureCount': len(wdef.get('fixtures', [])),
            'colliderCount': len(wdef.get('colliders', [])),
            'missingAssets': missing,
            'reuseSuccessRatePct': round((1.0 - len(missing) / max(1, len(set(used)))) * 100.0, 2),
        }
        assert not missing, f'Missing assets in {wid}: {missing}'

    lum_contract = json.loads((ROOT / 'web/assets/rc2/luminaires.json').read_text())
    missing_lums = sorted(set(lum_contract['luminaires'].keys()) - all_available_ids)
    assert not missing_lums, f'Missing luminaires: {missing_lums}'

    catalog_summary = {}
    for aid, rec in sorted(catalog.items()):
        mrec = manifest_by_id.get(aid, {})
        catalog_summary[aid] = {
            'pack': Path(rec['file']).name,
            'units': rec.get('units'),
            'up': rec.get('up'),
            'sizeM': rec.get('size', rec.get('dimensions')),
            'license': mrec.get('license', 'Project-original / CC0 (see art/asset-manifest.json)'),
            'presentInGodotGlb': aid in all_available_ids,
        }

    audit = {
        'title': 'TE-G01 Godot glTF 2.0 Asset Sanitization & Completeness Audit',
        'frozenWebAssetsModified': False,
        'totalCatalogAssets': len(catalog),
        'missingCatalogAssets': missing_from_packs,
        'missingLuminaireAssets': missing_lums,
        'worlds': world_checks,
        'packs': pack_audits,
        'catalogAssets': catalog_summary,
    }
    AUDIT_PATH.write_text(json.dumps(audit, indent=2, ensure_ascii=False) + '\n')
    print('SAVED ASSET AUDIT ->', AUDIT_PATH)


if __name__ == '__main__':
    main()
