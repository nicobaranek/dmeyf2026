"""Ejecuto SIN3 localmente. No uso la infraestructura de diciembre."""
from pathlib import Path
import hashlib
import os
import shutil
import subprocess
import sys

BASE = Path(sys.argv[1]).resolve() if len(sys.argv)>1 else Path(__file__).resolve().parents[1]
PAQUETE = BASE/'fuentes/sin3_agosto'
RAIZ = BASE/'reentrenamiento_sin3'

def sha256(p):
    with p.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()

def main():
    # Antes de entrenar compruebo que el código y el dataset sean los mismos.
    assert shutil.which('Rscript'), 'Falta Rscript'
    crudo = BASE/'datos_crudos/competencia_02_crudo.csv.gz'
    if not crudo.exists(): crudo = BASE/'competencia_02_crudo.csv.gz'
    assert crudo.is_file(), 'Falta el dataset crudo'
    assert sha256(crudo) == (PAQUETE/'raw_sha.txt').read_text().strip()
    for linea in (PAQUETE/'SHA256SUMS').read_text().splitlines():
        h, nombre = linea.split(maxsplit=1)
        assert sha256(PAQUETE/nombre.lstrip('*')) == h, nombre
    subprocess.run(['Rscript','-e','stopifnot(as.character(getRversion())=="4.6.1",as.character(packageVersion("lightgbm"))=="4.7.0.99",all(vapply(c("data.table","digest","jsonlite","R.utils"),requireNamespace,logical(1),quietly=TRUE)))'],check=True)
    assert not RAIZ.exists(), 'Ya hay una corrida local; no la sobrescribo.'
    RAIZ.mkdir()
    shutil.copytree(PAQUETE,RAIZ/'paquete')
    for nombre in ('resultados','salidas','datasets_bin'):
        (RAIZ/nombre).mkdir()
    env=os.environ.copy()
    env.update(TASK_ROOT=str(RAIZ),DATASET_PATH=str(crudo),WALK_IO=str(RAIZ/'datasets_bin'),WALK_CHILD=str(RAIZ/'paquete/child.R'),OMP_NUM_THREADS='6',OPENBLAS_NUM_THREADS='1')
    subprocess.run(['Rscript',str(RAIZ/'paquete/run.R')],cwd=RAIZ,env=env,check=True)
    assert (RAIZ/'resultados/COMPLETADO_32.txt').is_file()
    assert (RAIZ/'salidas/sin3_predicciones_32.tsv').is_file()
    print('SIN3 local:',RAIZ/'salidas/sin3_predicciones_32.tsv')

if __name__=='__main__':
    main()
