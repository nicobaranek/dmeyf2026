import json,base64,hashlib
from pathlib import Path
p=Path(__file__).resolve().parent
s=json.loads((p/'fuente_mayo.json').read_text())
for name,r in s['files'].items():
 q=Path(name)
 if q.is_absolute() or '..' in q.parts:raise ValueError('Ruta de fuente invalida')
 data=base64.b64decode(r['data'],validate=True)
 if hashlib.sha256(data).hexdigest()!=r['sha256']:raise ValueError('Hash de fuente invalido')
 f=p/'fuente_mayo'/q;f.parent.mkdir(parents=True,exist_ok=True);f.write_bytes(data)
print('FUENTE_MAYO_EXTRAIDA_VERIFICADA')
