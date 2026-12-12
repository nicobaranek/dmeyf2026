"""Reproduzco los dos envíos de agosto a partir de los scores archivados."""
from pathlib import Path
import hashlib
import json

import numpy as np
import pandas as pd

CLAVES = ['numero_de_cliente', 'foto_mes']
PESOS_ORIGINALES = {'EPIC': 25, 'INTRAMES64': 25, 'FIJO3000': 50}
PESOS_ALTERNATIVOS = {'CLASICA': 30, 'EPIC': 25, 'INTRAMES64': 20, 'SIN3': 15, 'FIJO3000': 10}


def sha256(p):
    with p.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def cargar(base):
    # No doy por hecho que dos archivos tengan el mismo orden de filas.
    config = json.loads((base/'config/ensambles.json').read_text())
    datos = base/'datos'
    maestro = datos/'MASTER_AGOSTO_FINAL.tsv'
    sin3 = datos/'sin3_predicciones_32.tsv'
    for p, clave in [(maestro, 'maestro_original'), (sin3, 'sin3')]:
        assert sha256(p) == config['sha256'][clave], p
    assert config['mes'] == 202108 and config['envios'] == 11000 and config['universo'] == 164647
    assert config['metodo'] == 'rank'
    assert config['original'] == PESOS_ORIGINALES and config['alternativo'] == PESOS_ALTERNATIVOS
    d = pd.read_csv(maestro, sep='\t')
    s = pd.read_csv(sin3, sep='\t')
    for t in (d, s):
        assert len(t) == config['universo'] and not t.duplicated(CLAVES).any()
        assert t.numero_de_cliente.is_unique and pd.api.types.is_integer_dtype(t.numero_de_cliente)
        assert set(t.foto_mes) == {config['mes']} and (t.numero_de_cliente > 0).all()
        assert not t.isna().any().any()
    assert set(s.n_modelos) == {32} and set(s.componente) == {'sin3'}
    d = d.merge(s[CLAVES+['prob']].rename(columns={'prob':'sin3_32'}),on=CLAVES,validate='one_to_one')
    assert len(d)==config['universo']
    columnas = d.columns.difference(CLAVES)
    assert np.isfinite(d[columnas]).all().all()
    assert d[columnas].apply(lambda c:c.between(0,1).all()).all()
    assert np.allclose(d.prob_promedio,(d.prob_230047+d.prob_230063)/2,atol=1e-14,rtol=0)
    assert np.allclose(d.intrames64,(d.intrames_nuevo32+d.intrames_extra32)/2,atol=1e-14,rtol=0)
    return d, config


def seleccionar(d, pesos, config, k=None, metodo='rank'):
    # Primero armo el score de cada familia; después ordeno los clientes.
    assert pesos and all(np.isfinite(p) and p>0 for p in pesos.values())
    assert np.isclose(sum(pesos.values()),100,atol=1e-12,rtol=0)
    assert metodo in ('rank','prob')
    if k is None: k=config['envios']
    assert isinstance(k,int) and 0<k<=len(d)
    columnas={config['familias'][nombre]['columna']: peso/100 for nombre,peso in pesos.items()}
    assert None not in columnas and len(columnas)==len(pesos) and set(columnas).issubset(d.columns)
    if metodo=='rank':
        score=sum(p*d[c].rank(method='average',pct=True) for c,p in columnas.items())
    else:
        score=sum(p*d[c] for c,p in columnas.items())
    ids=d.assign(score=score).sort_values(['score','numero_de_cliente'],ascending=[False,True]).head(k).numero_de_cliente
    assert len(ids)==k and ids.is_unique
    return ids


def ejecutar(base=Path('.')):
    base=Path(base).resolve()
    d,c=cargar(base)
    out=base/'resultado';out.mkdir(exist_ok=True)
    auditoria={}; conjuntos={}
    for nombre,pesos,refname in [('original',PESOS_ORIGINALES,'entrega_referencia.csv'),('alternativo',PESOS_ALTERNATIVOS,'alternativo_referencia.csv')]:
        ids=seleccionar(d,pesos,c)
        p=out/f'{nombre}_recalculado.csv'
        ids.to_csv(p,index=False,header=False,lineterminator='\n')
        # Los CSV de referencia no intervienen en el score ni en el corte.
        ref=base/'datos'/refname
        assert sha256(ref)==c['sha256'][nombre]
        ref_ids=pd.read_csv(ref,header=None)[0]
        assert len(ref_ids)==c['envios'] and ref_ids.is_unique
        conjuntos[nombre]=set(ids)
        auditoria[nombre]={'pesos':pesos,'modelos':sum(c['familias'][n]['semillas'] for n in pesos),'clientes':len(ids),'duplicados':int(ids.duplicated().sum()),'coincidencia_conjunto':set(ids)==set(ref_ids),'coincidencia_bytes':p.read_bytes()==ref.read_bytes(),'sha256_recalculado':sha256(p),'sha256_referencia':sha256(ref)}
        assert auditoria[nombre]['coincidencia_conjunto'], nombre
    assert auditoria['original']['coincidencia_bytes']
    comunes=len(conjuntos['original']&conjuntos['alternativo'])
    auditoria['comparacion']={'coincidentes':comunes,'reemplazos':c['envios']-comunes,'ganancia_alternativo_agosto':None}
    (out/'auditoria_ensambles.json').write_text(json.dumps(auditoria,indent=2,ensure_ascii=False)+'\n')
    return auditoria


if __name__=='__main__':
    print(json.dumps(ejecutar(Path(__file__).resolve().parent),indent=2,ensure_ascii=False))
