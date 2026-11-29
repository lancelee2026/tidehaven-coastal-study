"""Mirror a committed worktree with lossless Git-size parts, or restore that mirror."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

CHUNK = 48 * 1024 * 1024
INDEX = Path('.snapshot/files.json')
EXCLUDED = ('reference/', 'review/')
def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def safe_path(path):
    path = Path(path)
    if path.is_absolute() or '..' in path.parts:
        raise ValueError(f'Invalid snapshot path {path}')
    return path

def capture(project, mirror, baseline):
    def git(*args):
        return subprocess.check_output(['git', '-C', str(project), *args])
    if git('status','--porcelain', '--untracked-files=no'):
        raise SystemExit('Commit source changes before publishing a checkpoint.')
    entries = {}
    for raw in git('ls-files', '-z').decode().split('\0'):
        if not raw or raw.startswith(EXCLUDED):continue
        rel = safe_path(raw);src = project/rel
        if not src.is_file() or src.is_symlink():
            raise SystemExit(f'Snapshot expects a regular file: {src}')
        sha = digest(src);size = src.stat().st_size
        item = {'sha256':sha,'bytes':size}
        if size > 90*1024*1024:
            out = mirror/'.snapshot/parts'/sha;out.mkdir(parents=True,exist_ok=True)
            chunks=[]
            with src.open('rb') as stream:
                while data := stream.read(CHUNK):
                    part=out/f'{len(chunks):03d}';part.write_bytes(data)
                    chunks.append(part.relative_to(mirror).as_posix())
            item['parts']=chunks
        else:
            dst = mirror/rel;dst.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(src,dst)
        entries[raw]=item
    (mirror/INDEX).parent.mkdir(parents=True,exist_ok=True)
    (mirror/INDEX).write_text(json.dumps({'originalBaseline':baseline,'sourceCommit':git('rev-parse','HEAD').decode().strip(),
        'excludedLocalDirectories':EXCLUDED,'files':entries},indent=2,ensure_ascii=False)+'\n')
    print(f'Mirrored {len(entries)} files from {git("rev-parse","--short","HEAD").decode().strip()}')

def restore(mirror):
    files = json.loads((mirror/INDEX).read_text())['files']
    for name,item in files.items():
        dest=mirror/safe_path(name)
        parts=item.get('parts',[])
        if parts and not dest.exists():
            dest.parent.mkdir(parents=True,exist_ok=True);pending=dest.with_name(dest.name+'.restore')
            with pending.open('wb') as output:
                for part in parts:
                    with (mirror/safe_path(part)).open('rb') as stream:
                        shutil.copyfileobj(stream,output)
            if pending.stat().st_size!=item['bytes'] or digest(pending)!=item['sha256']:
                raise SystemExit(f'Invalid range or digest for {name}')
            pending.replace(dest)
        if not dest.is_file() or dest.stat().st_size!=item['bytes'] or digest(dest)!=item['sha256']:
            raise SystemExit(f'Missing or modified file: {name}')
    print(f'Verified {len(files)} files against SHA-256')

parser=argparse.ArgumentParser(description=__doc__)
sub=parser.add_subparsers(dest='command',required=True)
copy=sub.add_parser('capture');copy.add_argument('project',type=Path);copy.add_argument('mirror',type=Path);copy.add_argument('--baseline',required=True)
restore_parser=sub.add_parser('restore');restore_parser.add_argument('directory',nargs='?',default=Path.cwd(),type=Path)
args=parser.parse_args()
if args.command=='capture':capture(args.project.resolve(),args.mirror.resolve(),args.baseline)
else:restore(args.directory.resolve())
