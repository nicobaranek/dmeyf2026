import os,json,datetime
from pathlib import Path
r=Path(os.environ['TASK_ROOT'])
p={'utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'componente':'sin3','objetivo':32,'modelos_guardados':len(list((r/'resultados/FINAL').glob('pred_*.rds'))),'completado':(r/'resultados/COMPLETADO_32.txt').exists(),'predicciones_listas':sorted(f.name for f in (r/'salidas').glob('*predicciones*.tsv')),'ultimas_lineas':(r/'worker.log').read_text(errors='replace').splitlines()[-12:]}
if (r/'estado.json').exists():p['exit']=json.loads((r/'estado.json').read_text())
(r/'progress.json.tmp').write_text(json.dumps(p,indent=2));os.replace(r/'progress.json.tmp',r/'progress.json')
