import os,json,datetime,zipfile,hashlib
from pathlib import Path
r=Path(os.environ['TASK_ROOT']);p={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'experimento':'agosto_paralelo','componente':os.environ['COMPONENT'],'objetivo':32,'modelos_guardados':len(list((r/'resultados/FINAL').glob('*.txt.rds'))),'completado':(r/'resultados/COMPLETADO_32.txt').exists(),'parcial_por_tiempo':(r/'resultados/PARCIAL_POR_TIEMPO.txt').exists(),'predicciones_listas':[f.name for f in sorted((r/'salidas').glob('*predicciones*.tsv'))]}
if (r/'estado.json').exists():p['exit']=json.loads((r/'estado.json').read_text())
if (r/'worker.log').exists():p['ultimas_lineas']=(r/'worker.log').read_text(errors='replace').splitlines()[-12:]
(r/'progress.json.tmp').write_text(json.dumps(p,indent=2));os.replace(r/'progress.json.tmp',r/'progress.json')
manifest={}
with zipfile.ZipFile(r/'snapshot.zip.tmp','w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
 for folder in ['paquete','source','resultados','salidas']:
  for f in sorted((r/folder).rglob('*')):
   if not f.is_file() or f.name.endswith('.tmp'):continue
   data=f.read_bytes();name=str(f.relative_to(r));z.writestr(name,data);manifest[name]=hashlib.sha256(data).hexdigest()
 for n in ['worker.log','progress.json','estado.json','fuente.rds','dataset_SHA256.txt']:
  if (r/n).exists():
   data=(r/n).read_bytes();z.writestr(n,data);manifest[n]=hashlib.sha256(data).hexdigest()
 z.writestr('SHA256.json',json.dumps(manifest))
os.replace(r/'snapshot.zip.tmp',r/'snapshot.zip')
