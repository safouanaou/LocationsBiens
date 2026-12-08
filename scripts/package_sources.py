#!/usr/bin/env python3
"""Build a source-only handoff using an allow-list; no credentials or binaries."""
from pathlib import Path
import hashlib, zipfile
root=Path(__file__).resolve().parents[1]
files=[root/n for n in ['AGENTS.md','README.md','SETUP.md','IMPLEMENTATION_STATUS.md','.gitignore','config.example.ini','app/macos-linker.cfg']]
allowed={'.md','.pas','.lfm','.lpr','.lpi','.sql','.py','.ps1','.txt','.json','.example'}
for folder in ['docs','app','database','tests','report','scripts']:
 for p in sorted((root/folder).rglob('*')):
  rel=p.relative_to(root)
  if p.is_file() and p.suffix in allowed and not any(x in {'lib','__pycache__','backup'} for x in rel.parts): files.append(p)
# DLL is intentionally external to the source ZIP; instructions explain staging the original.
assert all(p.exists() for p in files)
assert all(p.name!='config.ini' and p.suffix.lower() not in {'.dll','.exe','.res','.ppu','.o'} for p in files)
out=root/'dist';out.mkdir(exist_ok=True)
manifest='\n'.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+str(p.relative_to(root)) for p in files)+'\n'
(out/'SOURCE_MANIFEST.sha256').write_text(manifest)
with zipfile.ZipFile(out/'LocationsBiens-sources.zip','w',zipfile.ZIP_DEFLATED) as z:
 for p in files: z.write(p,'LocationsBiens/'+str(p.relative_to(root)))
 z.writestr('LocationsBiens/SOURCE_MANIFEST.sha256',manifest)
with zipfile.ZipFile(out/'LocationsBiens-sources.zip') as z:
 assert z.testzip() is None
 assert len(z.namelist())==len(files)+1
print(f'PASS ZIP integrity: {len(files)} source/documentation files plus SHA-256 manifest')
print('dist/LocationsBiens-sources.zip')
