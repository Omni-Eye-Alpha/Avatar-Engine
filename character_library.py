"""Disk-only registry. Compatible, already rigged, self-contained GLBs only.
No model is loaded into Godot until selected for a new preview session.
"""
import hashlib,json,os,re,struct,sys,tempfile
from pathlib import Path
ROOT=(Path(os.environ.get('LOCALAPPDATA', str(Path.home()/'AppData'/'Local'))) if os.name=='nt' else Path(os.environ.get('XDG_DATA_HOME',str(Path.home()/'.local/share'))))/'avatar-engine-studio'
REG=ROOT/'characters.json'
REQUIRED={'jawopen','mouthsmileleft','mouthsmileright','browouterupleft','browouterupright','browinnerup','eyeblinkleft','eyeblinkright'}
def norm(s):return re.sub(r'[^a-z0-9]','',s.lower())
def digest(p):
 with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def inspect(p):
 with p.open('rb') as f:
  magic,version,total=struct.unpack('<4sII',f.read(12));n,kind=struct.unpack('<I4s',f.read(8))
  if magic!=b'glTF' or version!=2 or total!=p.stat().st_size or kind!=b'JSON' or not 0<n<32*1024*1024:raise ValueError('Invalid GLB header')
  j=json.loads(f.read(n))
 if any('uri' in x for x in j.get('buffers',[])+j.get('images',[])):raise ValueError('External resources unsupported; export self-contained GLB')
 nodes=j.get('nodes',[]);meshes=j.get('meshes',[]);skins=j.get('skins',[]);names=set();head=False;torso=False
 for node in nodes:
  if 'skin' not in node or 'mesh' not in node:continue
  joints={norm(nodes[i].get('name','')) for i in skins[node['skin']]['joints']};head|='head' in joints;torso|='ocnotorso050' in joints
  mesh=meshes[node['mesh']];targetnames=mesh.get('extras',{}).get('targetNames',[])
  if any(len(p.get('targets',[]))==len(targetnames) for p in mesh['primitives']):names.update(norm(n) for n in targetnames)
 if not head or not torso or not REQUIRED<=names:raise ValueError('Model does not have the required Avatar Engine head, torso and facial target profile; rig mapping is required first')
 return digest(p)
def read():
 if not REG.exists():return {}
 data=json.loads(REG.read_text());assert isinstance(data,dict);return data
def register(key,path):
 if not re.fullmatch(r'[A-Za-z0-9_-]{1,48}',key) or key.lower()=='ocno':raise ValueError('Use a unique ID (letters, digits, underscore, hyphen); ocno is reserved')
 p=Path(path).expanduser().resolve(strict=True);h=inspect(p);data=read()
 if key in data:raise ValueError('ID already registered')
 data[key]={'path':str(p),'sha256':h};ROOT.mkdir(parents=True,exist_ok=True)
 with tempfile.NamedTemporaryFile('w',dir=ROOT,delete=False) as f:json.dump(data,f,indent=2);tmp=f.name
 os.replace(tmp,REG)
def resolve(key):
 item=read()[key];p=Path(item['path']);h=digest(p)
 if h!=item['sha256']:raise ValueError('Registered asset has changed; register the revised asset with a new ID')
 return p,h
def main():
 args=sys.argv[1:]
 if args==['list']:
  print('\n'.join(read()) or '(No registered characters)')
 elif len(args)==3 and args[0]=='register':register(args[1],args[2]);print('Registered on disk; no model loaded.')
 elif len(args)==2 and args[0]=='resolve':
  p,h=resolve(args[1]);print(p);print(h)
 else:raise ValueError('Usage: character_library.py list | register ID FILE.glb | resolve ID')
if __name__=='__main__':
 try:main()
 except (OSError,ValueError,KeyError,IndexError,TypeError,struct.error,AssertionError) as e:raise SystemExit('Character library: '+str(e))
