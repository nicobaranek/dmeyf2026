"""Reproducción local a partir de los respaldos de diciembre. No administra VMs."""
from pathlib import Path, PurePosixPath
from datetime import datetime, timedelta, timezone
import hashlib
import json
import os
import re
import subprocess
import sys
import zipfile
import shutil
import argparse

import numpy as np
import pandas as pd

BASE = Path(sys.argv[1]).resolve()
REPETIR_BO = '--repetir-bo' in sys.argv[2:]
DATOS = BASE / 'datos_crudos'
RESPALDOS = BASE / 'respaldos'
TRABAJO = BASE / 'reentrenamiento'
SALIDA = BASE / 'resultado'
CLAVES = ['numero_de_cliente', 'foto_mes']
CORRIDAS = ('epic', 'componentes', 'control', 'intrames', 'intrames_extra', 'avg', 'clasavg')
N_ESPERADOS = {'epic': 256, 'componentes': 163, 'control': 32, 'intrames': 32,
               'intrames_extra': 32, 'avg': 32, 'clasavg': 32}


def sha256(path):
    with open(path, 'rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def ejecutar_r(script, raiz, entorno=None, args=()):
    # Uso los mismos scripts de R y el mismo proceso hijo que en la corrida original.
    env = os.environ.copy()
    env.update({'TASK_ROOT': str(raiz), 'WALK_IO': str(raiz / 'datasets_bin'),
                'WALK_CHILD': str(raiz / 'paquete/child.R'),
                'OMP_NUM_THREADS': '6', 'OPENBLAS_NUM_THREADS': '1'})
    if entorno:
        env.update(entorno)
    subprocess.run(['Rscript', str(script), *args], cwd=raiz, env=env, check=True)


def recuperar(nombre):
    """Extraigo solamente código, parámetros congelados y evidencia de las corridas."""
    raiz = TRABAJO / nombre
    raiz.mkdir(parents=True, exist_ok=True)
    archivo = RESPALDOS / (nombre + '.zip')
    with zipfile.ZipFile(archivo) as z:
        manifesto = json.loads(z.read('SHA256.json'))
        archivos = set(z.namelist())
        modelos = [x for x in archivos if x.startswith('resultados/') and x.endswith('.txt.rds')
                   and ('/FINAL/' in x or '/EPIC/' in x)]
        assert len(modelos) == N_ESPERADOS[nombre], (nombre, len(modelos))
        for x in archivos-{'SHA256.json'}:
            assert x in manifesto and hashlib.sha256(z.read(x)).hexdigest() == manifesto[x], (nombre, x)
        # No copio modelos ni cachés de entrenamiento: esta ruta vuelve a entrenar.
        extras = {'dataset_SHA256.txt', 'fuente.rds', 'fuentes.rds',
                  'resultados/primigenia_230047/fuentes_verificadas.rds',
                  'bo_230063/resultados/bo_230063/seleccion.rds',
                  'bo_230063/resultados/bo_230063/BO_log.txt',
                  'bo_230063/resultados/bo_230063/BO_archive.rds'}
        elegidos = [x for x in archivos if not x.endswith('/') and
                    (x.startswith(('paquete/', 'source/')) or x in extras or x in modelos or
                     x.endswith('/sessionInfo.txt') or x.endswith('/features.tsv') or
                     ('/salidas/' in x and x.endswith('.rds')) or
                     (x.startswith('salidas/') and x.endswith('.rds')))]
        for x in elegidos:
            rel = PurePosixPath(x)
            assert not rel.is_absolute() and '..' not in rel.parts, x
            assert x in manifesto, x
            contenido = z.read(x)
            assert hashlib.sha256(contenido).hexdigest() == manifesto[x], x
            # Conservo sessionInfo y features por separado para evitar reusar checkpoints.
            destino = raiz / x
            if x in modelos or (x.startswith('resultados/') and x.endswith(('/sessionInfo.txt','/features.tsv'))):
                destino = raiz / 'evidencia' / x
            destino.parent.mkdir(parents=True, exist_ok=True)
            destino.write_bytes(contenido)
        assert (raiz / 'paquete/common.R').is_file()
        assert (raiz / 'dataset_SHA256.txt').is_file()
        print(nombre, ':', len(modelos), 'metadatos de modelos en respaldo; fuentes extraídas y verificadas', flush=True)
    # Verifico también el manifiesto original del paquete.
    for linea in (raiz / 'paquete/SHA256SUMS').read_text().splitlines():
        if not linea.strip():
            continue
        esperado, archivo = linea.split(maxsplit=1)
        assert sha256(raiz / 'paquete' / archivo.lstrip('*')) == esperado, (nombre, archivo)
    return raiz


def preparar_datos():
    # Reconstruyo el target con el código de EPIC. El hash del CSV procesado manda.
    DATOS.mkdir(exist_ok=True)
    esperado = json.loads((BASE/'datos/auditoria_respaldos.json').read_text())[0]['sha_dataset_procesado']
    procesado = DATOS/'competencia_02.csv'
    if procesado.is_file():
        assert sha256(procesado)==esperado, 'El CSV procesado no coincide con el original.'
        return [procesado]
    raw = DATOS/'competencia_02_crudo.csv.gz'
    if not raw.is_file():
        raw = BASE/'competencia_02_crudo.csv.gz'
    assert raw.is_file(), 'Colocar competencia_02_crudo.csv.gz en datos_crudos/'
    assert sha256(raw)=='6c3ec2fb4d94521c0c3cc72988c4019c8b65a157d81e0f3b6d7e1b87e0c306f4', 'Dataset crudo distinto.'
    codigo = (BASE/'fuentes/agosto_dos_primigenias/run_bo.R').read_text()
    inicio = codigo.index('# Ruta del YAML, sin sustituirla por una ruta personal')
    fin = codigo.index('# carpeta de trabajo',inicio)
    trozo = codigo[inicio:fin].replace('file.path(PARAM$data_dir, "competencia_02_crudo.csv")','commandArgs(TRUE)[1]').replace('file.path(PARAM$data_dir, "competencia_02.csv")','commandArgs(TRUE)[2]')
    script = TRABAJO/'armar_target_epic.R'
    script.write_text('library(data.table)\n'+trozo)
    generado=DATOS/'reconstruido_epic.csv'
    ejecutar_r(script,TRABAJO,args=(str(raw),str(generado)))
    if sha256(generado)==esperado:
        return [generado]
    # La otra receta usada en diciembre enmascaraba julio/agosto. La pruebo solo si hace falta.
    alterno=DATOS/'reconstruido_paralelo.csv'
    texto=(BASE/'fuentes/agosto_paralelo/dataset.R').read_text()
    i=texto.index('choices<-c(');j=texto.index('choices<-choices[file.exists(choices)]',i)
    texto=texto[:i]+'choices<-commandArgs(TRUE)[1]\n'+texto[j:]
    texto=texto.replace("out<-file.path(root,'competencia_02.csv')",'out<-commandArgs(TRUE)[2]')
    script=TRABAJO/'armar_target_paralelo.R';script.write_text(texto)
    ejecutar_r(script,TRABAJO,args=(str(raw),str(alterno)))
    assert sha256(alterno)==esperado, 'Ninguna reconstrucción coincide con el CSV procesado original; no sigo.'
    return [alterno]


def chequear_entorno(raices):
    # Antes de entrenar, reviso que se pueda recuperar la versión efectiva de R/LightGBM.
    comando = ['Rscript', '-e', 'cat(as.character(getRversion()), "\\n", as.character(packageVersion("lightgbm")), sep="")']
    version_r, version_lgb = subprocess.check_output(comando, text=True).strip().splitlines()
    subprocess.run(['Rscript', '-e', 'stopifnot(all(vapply(c("data.table","lightgbm","digest","jsonlite","Rcpp","R.utils"), requireNamespace, logical(1), quietly=TRUE)))'], check=True)
    for nombre, raiz in raices.items():
        sesiones = list((raiz / 'evidencia').rglob('sessionInfo.txt'))
        assert sesiones, f'Falta sessionInfo de {nombre}'
        for f in sesiones:
            t = f.read_text(errors='replace')
            r = re.search(r'R version\s+([0-9.]+)', t)
            lgb = re.search(r'\blightgbm_([0-9.]+)', t)
            assert r and lgb, f'No puedo leer versiones en {f}'
            assert version_r == r[1] and version_lgb == lgb[1], (nombre, version_r, version_lgb, r[1], lgb[1])
    print('R y LightGBM coinciden con los respaldos:', version_r, version_lgb)


def adaptar_rutas(raices):
    # Las fuentes originales del respaldo quedan intactas en evidencia/paquete.
    # Solo cambio las rutas absolutas para poder ejecutar fuera de las VMs.
    for nombre, raiz in raices.items():
        import shutil
        original = raiz / 'evidencia/paquete'
        shutil.copytree(raiz / 'paquete', original, dirs_exist_ok=True)
        f = raiz / 'paquete/common.R'
        texto = f.read_text()
        texto = texto.replace("'/home/ds/epic_run/datasets/competencia_02.csv'", "Sys.getenv('DATASET_PATH')")
        f.write_text(texto)
    raiz = raices['epic']
    f = raiz / 'paquete/run_primera.R'
    texto = f.read_text()
    antiguo = "epic<-verify_source('/home/ds/epic_run/resultados/sin_internet_230047','modelitos',128L)"
    assert antiguo in texto
    # Uso exactamente los parámetros y la lista de atributos que había verificado aquella corrida.
    nuevo = "epic<-readRDS(file.path(ROOT,'resultados/primigenia_230047/fuentes_verificadas.rds'))$epic"
    f.write_text(texto.replace(antiguo, nuevo))


def repetir_bo(dataset, raiz_epic):
    # Rehago las dos búsquedas en carpetas nuevas; uso el mismo código y la misma semilla primigenia.
    # Si cambian las configuraciones ganadoras, no digo que reproduje la BO original.
    hp=json.loads((BASE/'datos/hiperparametros_efectivos.json').read_text())
    filas=[]
    for semilla in (230047,230063):
        raiz=TRABAJO/f'bo_repetida_{semilla}'
        raiz.mkdir(); paquete=raiz/'paquete'; resultados=raiz/'resultados';resultados.mkdir()
        if semilla==230047:
            shutil.copytree(BASE/'fuentes/originales/epic_sin_internet_v1',paquete)
            cfg=paquete/'config-sin_internet.yaml'; nombre='sin_internet_230047'
            script=paquete/'run.R'; codigo=script.read_text()
            # Corto después de la BO, antes de los 128 finales de junio.
            codigo=codigo.split('# libero la memoria de la BO',1)[0]
            assert 'Bayesian Optimization END' in codigo
            codigo=codigo.replace('/home/ds/epic_run',str(raiz))
            codigo=codigo.replace('yaml_parametros <- "config-epic.yaml"',f'yaml_parametros <- "{cfg}"')
            archivo_hash=resultados/'dataset_SHA256.txt'
        else:
            shutil.copytree(raiz_epic/'evidencia/paquete',paquete)
            cfg=paquete/'config_bo.yaml';nombre='bo_230063'
            script=paquete/'run_bo.R';codigo=script.read_text().replace('/home/ds/epic_agosto_dos_v1',str(raiz))
            archivo_hash=raiz/'dataset_SHA256.txt'
        # Cambio rutas, no la lógica de EPIC ni los parámetros de búsqueda.
        texto=cfg.read_text()
        texto=re.sub(r'(?m)^  datasets:.*$',f'  datasets: "{dataset.parent}"',texto)
        texto=re.sub(r'(?m)^  exp:.*$',f'  exp: "{resultados}"',texto)
        cfg.write_text(texto)
        destino=dataset.parent/'competencia_02.csv'
        if dataset!=destino and not destino.exists():
            destino.symlink_to(dataset)
        assert sha256(destino)==sha256(dataset)
        archivo_hash.write_text(sha256(dataset)+'  '+str(dataset)+'\n')
        script.write_text(codigo)
        ejecutar_r(script,raiz)
        log=resultados/nombre/'BO_log.txt'
        tab=pd.read_csv(log,sep='\t');assert len(tab)==18 and tab['iter'].nunique()==18
        ganador=tab.loc[tab.metrica.idxmax()]
        original=hp[f'epic_{semilla}']
        for campo in ('learning_rate','min_sum_hessian_in_leaf','num_iterations','num_leaves'):
            assert np.isclose(float(ganador[campo]),float(original[campo]),rtol=1e-12,atol=1e-12),(semilla,campo,ganador[campo],original[campo])
        assert int(ganador['iter'])==int(original['iter'])
        tab.to_csv(SALIDA/f'BO_{semilla}_repetida.tsv',sep='\t',index=False)
        filas.append({'primigenia':semilla,'iter':int(ganador['iter']),'ganancia':float(ganador['ganancia'])})
    pd.DataFrame(filas).to_csv(SALIDA/'BO_repetida_control.csv',index=False)

def unir_predicciones(raices):
    # Reconstruyo el maestro desde las salidas nuevas, sin consultar la referencia.
    x = pd.read_csv(raices['epic'] / 'resultados/predicciones_agosto_dos.tsv', sep='\t')
    x = x[CLAVES + ['prob_230047','prob_230063','prob_promedio']]
    assert len(x) == 164647 and not x.duplicated(CLAVES).any() and set(x.foto_mes) == {202108}
    componentes = raices['componentes'] / 'resultados'
    fuentes = [(componentes/'clasica/predicciones_32.tsv','clasica32'),
               (componentes/'clasica/predicciones_128.tsv','clasica128'),
               (componentes/'fijo/predicciones_3.tsv','fijo3'),
               (componentes/'intrames/predicciones_32.tsv','intrames32'),
               (raices['control']/'salidas/control_predicciones_32.tsv','control_nuevo32'),
               (raices['intrames']/'salidas/intrames_predicciones_32.tsv','intrames_nuevo32'),
               (raices['avg']/'salidas/avg_predicciones_32.tsv','avg32'),
               (raices['clasavg']/'salidas/control_predicciones_32.tsv','clasavg32'),
               (raices['intrames_extra']/'salidas/intrames_predicciones_32.tsv','intrames_extra32')]
    for f, nombre in fuentes:
        d = pd.read_csv(f, sep='\t')
        assert len(d) == len(x) and not d.duplicated(CLAVES).any(), f
        if 'n_modelos' in d:
            assert set(d.n_modelos) == {32}, f
        assert d.prob.between(0,1).all(), f
        x = x.merge(d[CLAVES+['prob']].rename(columns={'prob':nombre}), on=CLAVES,
                    validate='one_to_one')
        assert len(x) == 164647, nombre
    x['intrames64'] = (x.intrames_nuevo32+x.intrames_extra32)/2
    assert not x.isna().any().any()
    assert np.isfinite(x.drop(columns=CLAVES)).all().all()
    x.to_csv(SALIDA/'MASTER_REENTRENADO.tsv', sep='\t', index=False)
    print('Maestro regenerado:', x.shape)


def auditar_modelos(raices):
    # Controlo que cada semilla nueva sea la misma que quedó archivada y que no haya cambios de parámetros.
    # El hash del árbol es un control adicional; los IDs se vuelven a comprobar al final de la notebook.
    for nombre, raiz in raices.items():
        ejecutar_r(BASE/'fuentes/auditar_modelos.R', raiz, args=(str(raiz), str(SALIDA/nombre)))


def main():
    # Uso una carpeta nueva para no mezclar modelos previos con este entrenamiento.
    assert shutil.which('Rscript'), 'Falta Rscript (R 4.6.1 y LightGBM 4.7.0.99).'
    assert not TRABAJO.exists(), 'Ya existe reentrenamiento/. Conservar ese trabajo y usar una carpeta nueva.'
    TRABAJO.mkdir()
    raices = {nombre: recuperar(nombre) for nombre in CORRIDAS}
    chequear_entorno(raices)
    candidatos = preparar_datos()
    datos_corrida = {}
    hashes = {str(p): sha256(p) for p in candidatos}
    for nombre, raiz in raices.items():
        esperado = (raiz/'dataset_SHA256.txt').read_text().split()[0]
        especifico = DATOS/nombre/'competencia_02.csv'
        if especifico.is_file():
            hashes[str(especifico)] = sha256(especifico)
        opciones = [p for p,h in hashes.items() if h == esperado]
        assert opciones, f'{nombre}: falta el dataset con SHA256 {esperado}. No entreno sobre otra versión.'
        datos_corrida[nombre] = opciones[0]
    adaptar_rutas(raices)
    if REPETIR_BO:
        paquetes=('data.table','R.utils','rlist','rlang','ulimit','primes','bbotk','mlr3','mlr3mbo','mlr3learners','mlr3tuning','DiceKriging','lightgbm','yaml','paradox','Rcpp','digest','jsonlite','lubridate')
        lista=','.join('\"'+x+'\"' for x in paquetes)
        subprocess.run(['Rscript','-e',f'stopifnot(all(vapply(c({lista}),requireNamespace,logical(1),quietly=TRUE)))'],check=True)
        repetir_bo(Path(datos_corrida['epic']),raices['epic'])
    # Recién acá inicio entrenamiento. Todo se ejecuta localmente, sin comandos gcloud compute.
    deadline = (datetime.now(timezone.utc) + timedelta(days=3)).strftime('%Y-%m-%dT%H:%M:%SZ')
    def correr(nombre, script, args=(), componente=None):
        raiz = raices[nombre]
        env = {'DATASET_PATH':datos_corrida[nombre], 'DEADLINE':deadline}
        if nombre == 'epic':
            # Las dos primigenias no comparten el binning del dataset.
            etapa = 'primera' if script == 'run_primera.R' else 'segunda'
            env['WALK_IO'] = str(raiz / 'datasets_bin' / etapa)
        if componente:
            env['COMPONENT'] = componente
        print('Inicio', nombre, script, args, flush=True)
        ejecutar_r(raiz/'paquete'/script, raiz, env, args)
    correr('epic','run_primera.R')
    correr('epic','run_segunda.R')
    for comp,n in [('clasica',32),('clasica',128),('fijo',3),('intrames',32)]:
        correr('componentes','run.R',(comp,str(n)))
    for nombre,comp in [('control','control'),('intrames','intrames'),('intrames_extra','intrames'),('avg','avg'),('clasavg','control')]:
        correr(nombre,'run.R',componente=comp)
        assert (raices[nombre]/'resultados/COMPLETADO_32.txt').is_file(), f'{nombre}: no terminó'
    auditar_modelos(raices)
    unir_predicciones(raices)


if __name__ == '__main__':
    main()
