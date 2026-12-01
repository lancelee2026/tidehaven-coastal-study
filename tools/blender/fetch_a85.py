"""Validate or fetch the three pinned tevy CC0 sources used by A8.5."""
from concurrent.futures import ThreadPoolExecutor
from fetch_a5 import tevy

DONORS=('split-firewood-stack','book-row-with-leaning-book','upright-book-row')

if __name__=='__main__':
    with ThreadPoolExecutor(max_workers=3) as workers:
        for job in [workers.submit(tevy,name,1) for name in DONORS]:
            job.result()
