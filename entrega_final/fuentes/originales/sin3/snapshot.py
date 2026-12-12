import hashlib,json,zipfile,os
from pathlib import Path
root=Path('/home/ds/epic_run')
out=root/'snapshot.zip.tmp'
manifest={}
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED) as z:
 for folder in [root/'resultados',root/'paquete']:
  if folder.exists():
   for f in sorted(folder.rglob('*')):
    if not f.is_file() or f.name.endswith('.tmp') or f.name.endswith('.ipynb'): continue
    data=f.read_bytes();name=str(f.relative_to(root));z.writestr(name,data)
    manifest[name]=hashlib.sha256(data).hexdigest()
 for f in [root/'worker.log',root/'estado.json']:
  if f.exists():
   data=f.read_bytes();z.writestr(f.name,data);manifest[f.name]=hashlib.sha256(data).hexdigest()
 z.writestr('SHA256.json',json.dumps(manifest,indent=2))
os.replace(out,root/'snapshot.zip')

import csv,datetime
progress={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'jobs':[]}
for folder in sorted((root/'resultados').glob('*_230047')):
 bo=folder/'BO_log.txt'
 rows=list(csv.DictReader(bo.open(),delimiter='\t')) if bo.exists() else []
 progress['jobs'].append({'name':folder.name,'bo_evaluaciones':len({(r['learning_rate'],r['min_sum_hessian_in_leaf_log']) for r in rows}),'bo_registros_historicos':len(rows),'bo_objetivo':18,
  'bo_modelos_guardados':len(list((folder/'cache_BO').glob('*.txt.rds'))),
  'modelos_finales':len(list((folder/'modelitos').glob('*.txt.rds'))),'finales_objetivo':128,'seleccion_BO_recuperada':True,'BO_incompleta':len({(r['learning_rate'],r['min_sum_hessian_in_leaf_log']) for r in rows})<18,
  'completado':(folder/'COMPLETADO.txt').exists()})
if (root/'estado.json').exists():progress['exit']=json.loads((root/'estado.json').read_text())
(root/'progress.json.tmp').write_text(json.dumps(progress,indent=2))
os.replace(root/'progress.json.tmp',root/'progress.json')
