"""Verify and fetch the pinned tevy garden assets used by A8."""
from concurrent.futures import ThreadPoolExecutor
import json

from fetch_a5 import SOURCES, tevy
from fetch_interior_assets import save

SLUGS = ('wildflower-patch','lavender-clump','blue-hydrangea','creeping-ivy','olive-tree')


def olive_mid():
    folder=SOURCES/'olive-tree-lod1'
    record=json.loads((folder/'provider.json').read_text())
    save(folder/'source.glb',record['download'],record['sha256'])


if __name__=='__main__':
    with ThreadPoolExecutor(max_workers=5) as workers:
        jobs=[workers.submit(tevy,slug,1) for slug in SLUGS]
        jobs.append(workers.submit(olive_mid))
        for job in jobs:
            job.result()
