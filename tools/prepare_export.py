"""Mirror the original binary payload for FileAccess in exported PCKs."""
from pathlib import Path
import shutil
root=Path(__file__).resolve().parents[1]/'project'
target=root/'portable_raw'
if target.exists():shutil.rmtree(target)
for directory in ('ui','effects','cinematic_maps','chibi'):
 for src in (root/directory).glob('*'):
  if src.is_file() and src.suffix.lower() in ('.png','.mp3','.glb'):
   dst=target/directory/(src.name+'.bin');dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(src,dst)
   assert src.read_bytes()==dst.read_bytes()
print('Prepared export payload:',len(list(target.rglob('*.bin'))),'assets')
