"""Fetch the published CC0 sources selected for A5, with pinned versions."""
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path

from fetch_interior_assets import fetch, save

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT/'art/library/sources'
TEVY = {
    'rumpled-single-bed': 1, 'cupboard': 2, 'scholars-writing-desk': 1,
    'wooden-chair': 1, 'open-book': 1, 'blue-enamel-mug': 1,
    'dome-pendant-lamp': 1, 'green-enamel-pendant-lamp': 1,
    'cream-two-slice-toaster': 1,
}
POLY = 'painted_wooden_nightstand'


def tevy(slug, version):
    folder = SOURCES/slug
    index = folder/'provider.json'
    page = 'https://tevy.dev/models/'+slug
    url = f'{page}/v{version}/lod0.glb'
    if index.exists():
        record = json.loads(index.read_text())
        if record['download'] != url:
            raise ValueError(f'Mismatched pinned version for {slug}')
        save(folder/'source.glb', url, record['sha256'])
        return
    html = fetch(page).decode()
    if url not in html or ('CC0 1.0' not in html and 'creativecommons.org/publicdomain/zero/1.0' not in html):
        raise ValueError(f'Unverified public-domain source: {slug}')
    digest = save(folder/'source.glb', url)
    index.write_text(json.dumps(dict(author='tevy', license='CC0 1.0', source=page,
        download=url, version=version, sha256=digest), indent=2)+'\n')


def nightstand():
    folder = SOURCES/POLY.replace('_','-')
    index = folder/'provider.json'
    if not index.exists():
        info = json.loads(fetch('https://api.polyhaven.com/info/'+POLY))
        model = json.loads(fetch('https://api.polyhaven.com/files/'+POLY))['gltf']['1k']['gltf']
        folder.mkdir(parents=True, exist_ok=True)
        index.write_text(json.dumps(dict(author=info['authors'], name=info['name'], model=model),indent=2)+'\n')
    model=json.loads(index.read_text())['model']
    for name, file in [(POLY+'.gltf', model), *model['include'].items()]:
        save(folder/name, file['url'], file['md5'], 'md5')


if __name__ == '__main__':
    with ThreadPoolExecutor(max_workers=5) as workers:
        jobs = [workers.submit(tevy, slug, version) for slug, version in TEVY.items()]
        jobs.append(workers.submit(nightstand))
        for job in jobs:
            job.result()
