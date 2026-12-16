"""Read fingerprints only. Keep individual hashes outside the public tree."""
import hashlib,json,sys
from pathlib import Path
d=json.loads(Path('handoff/evidence/ocean-art-01/real-save-fingerprints.json').read_bytes())
base=Path(d['userDataDir']).expanduser()
assert base.is_dir() and d['before']==d['after']
out={}
for group,members in d['before'].items():
    for name in members:
        f=base/name
        assert f.resolve().is_relative_to(base.resolve()) and not f.is_symlink()
        out[name]=hashlib.sha256(f.read_bytes()).hexdigest() if f.is_file() else ('directory' if f.is_dir() else 'absent')
assert len(out)==19
with Path(sys.argv[1]).open('x') as fp: json.dump(out,fp,sort_keys=True)
print(len(out),'fingerprints',sum(v!='absent' for v in out.values()),'present')
