import os,json,hashlib,zipfile,datetime
from pathlib import Path
root=Path('/home/ds/epic_fixed6000')
tmp=root/'snapshot.zip.tmp';manifest={}
with zipfile.ZipFile(tmp,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
 for folder in [root/'paquete',root/'resultados']:
  for f in sorted(folder.rglob('*')):
   if not f.is_file() or f.name.endswith('.tmp'):continue
   try:data=f.read_bytes()
   except FileNotFoundError:continue
   name=str(f.relative_to(root));z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 for name in ['worker.log','estado.json']:
  f=root/name
  if f.exists():
   data=f.read_bytes();z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 z.writestr('SHA256.json',json.dumps(manifest))
os.replace(tmp,root/'snapshot.zip')
folder=root/'resultados/fijo6000_230047';advance=folder/'avance.json'
progress={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'experimento':'fijo6000_sin_internet','objetivo':6000,'semillas':1,'completado':(folder/'COMPLETADO.txt').exists()}
if advance.exists():progress['avance']=json.loads(advance.read_text())
if (folder/'resultados_parciales.tsv').exists():progress['ganancias']=(folder/'resultados_parciales.tsv').read_text()
if (root/'estado.json').exists():progress['exit']=json.loads((root/'estado.json').read_text())
(root/'progress.json.tmp').write_text(json.dumps(progress,indent=2));os.replace(root/'progress.json.tmp',root/'progress.json')
