from pathlib import Path
import hashlib, json, zipfile, re, sys
import pandas as pd
from leer_rds import RDS

base=Path(sys.argv[1]).resolve()
registrados=json.loads((base/'datos/auditoria_respaldos.json').read_text())
seeds=json.loads((base/'datos/semillas_efectivas.json').read_text())
hp=json.loads((base/'datos/hiperparametros_efectivos.json').read_text())
cuenta={k:[] for k in seeds}
for registro in registrados:
    nombre=registro['corrida']; p=base/'respaldos'/f'{nombre}.zip'
    assert hashlib.sha256(p.read_bytes()).hexdigest()==registro['sha256']
    with zipfile.ZipFile(p) as z:
        assert z.testzip() is None
        man=json.loads(z.read('SHA256.json'))
        for a in z.namelist():
            if a!='SHA256.json':
                assert hashlib.sha256(z.read(a)).hexdigest()==man[a],(nombre,a)
        modelos=[a for a in z.namelist() if a.startswith('resultados/') and a.endswith('.txt.rds')]
        assert len(modelos)==registro['modelos']
        for a in modelos:
            grupo=nombre
            if nombre=='epic':grupo=a.split('/')[1].replace('primigenia_','epic_')
            if nombre=='componentes':grupo={'clasica':'clasica128','fijo':'fijo3','intrames':'intrames32'}[a.split('/')[1]]
            m=RDS(z.read(a)).read(); param=dict(m['params']);seed=param.pop('seed')
            assert int(re.search(r'_(\d+)\.txt\.rds$',a)[1])==seed
            assert param==hp[grupo],(grupo,seed)
            cuenta[grupo].append(seed)
        assert z.read('dataset_SHA256.txt').decode().split()[0]==registro['sha_dataset_procesado']
for g,v in cuenta.items():
    assert sorted(v)==sorted(seeds[g]) and len(v)==len(set(v)),g
assert sum(map(len,cuenta.values()))==579
assert set(cuenta['intrames']).isdisjoint(cuenta['intrames_extra'])
print('7 respaldos; 579 metadatos de modelos; hiperparámetros y semillas comprobados.')
