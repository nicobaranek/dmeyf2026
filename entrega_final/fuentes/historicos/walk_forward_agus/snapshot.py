import json,datetime,zipfile,hashlib,os
from pathlib import Path
root=Path(os.environ.get('WALK_ROOT','/home/ds/epic_walk_mayo_v1'))
r=root/'resultados/walk_mayo_230047'
p={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'experimento':'walk_mayo','bo_objetivo':18,'bo_evaluaciones':len(list((r/'cache_objectives').glob('*.rds'))),'modelos_epic':len(list((r/'modelitos').glob('*.txt.rds'))),'objetivo_epic':128,'modelos_fijos':len(list((r/'fixed').glob('*.txt.rds'))),'objetivo_fijos':3,'completado':(r/'COMPLETADO.txt').exists()}
for name,key in [('estado.json','exit')]:
 if (root/name).exists():p[key]=json.loads((root/name).read_text())
if (r/'entrenando.json').exists():p['entrenando']=json.loads((r/'entrenando.json').read_text())
if (r/'comparacion_mayo.tsv').exists():p['comparacion']=(r/'comparacion_mayo.tsv').read_text()
if (root/'worker.log').exists():p['ultimas_lineas']=(root/'worker.log').read_text(errors='replace').splitlines()[-12:]
(root/'progress.json.tmp').write_text(json.dumps(p,indent=2));os.replace(root/'progress.json.tmp',root/'progress.json')
manifest={}
with zipfile.ZipFile(root/'snapshot.zip.tmp','w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
 for folder in [root/'paquete',root/'resultados']:
  for f in sorted(folder.rglob('*')):
   if not f.is_file() or f.name.endswith('.tmp'):continue
   try:data=f.read_bytes()
   except FileNotFoundError:continue
   name=str(f.relative_to(root));z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 for name in ['worker.log','estado.json','progress.json']:
  if (root/name).exists():
   data=(root/name).read_bytes();z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 z.writestr('SHA256.json',json.dumps(manifest))
os.replace(root/'snapshot.zip.tmp',root/'snapshot.zip')
