import json,datetime,zipfile,hashlib,os
from pathlib import Path
root=Path(os.environ['TASK_ROOT']);r=root/'resultados'
p={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'completado':(r/'COMPLETADO.txt').exists(),'experimento':'agosto','modelos':{}}
for phase in ['primigenia_230047/EPIC','primigenia_230063/EPIC']:
 p['modelos'][phase]=len(list((r/phase).glob('*.txt.rds')))
p['bo_segunda']=len(list((root/'bo_230063/resultados/bo_230063/cache_objectives').glob('*.rds')))
p['primera_completa']=(r/'primigenia_230047/PRIMERA_COMPLETA.txt').exists()
if (root/'estado.json').exists():p['exit']=json.loads((root/'estado.json').read_text())
for f in r.rglob('entrenando.json'):
 try:p.setdefault('entrenando',{})[str(f.relative_to(r))]=json.loads(f.read_text())
 except (ValueError,OSError):pass
if (r/'comparacion.tsv').exists():p['comparacion']=(r/'comparacion.tsv').read_text()
if (root/'worker.log').exists():p['ultimas_lineas']=(root/'worker.log').read_text(errors='replace').splitlines()[-15:]
(root/'progress.json.tmp').write_text(json.dumps(p,indent=2));os.replace(root/'progress.json.tmp',root/'progress.json')
manifest={}
with zipfile.ZipFile(root/'snapshot.zip.tmp','w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
 for folder in [root/'paquete',r,root/'bo_230063/resultados']:
  for f in sorted(folder.rglob('*')):
   if not f.is_file() or f.name.endswith('.tmp'):continue
   try:data=f.read_bytes()
   except FileNotFoundError:continue
   name=str(f.relative_to(root));z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 for name in ['worker.log','estado.json','progress.json','dataset_SHA256.txt']:
  if (root/name).exists():
   data=(root/name).read_bytes();z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 z.writestr('SHA256.json',json.dumps(manifest))
os.replace(root/'snapshot.zip.tmp',root/'snapshot.zip')
