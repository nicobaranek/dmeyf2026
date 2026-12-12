# DMEyF 2026 | Nicolás Baranek

Predicción de bajas de clientes Premium, foto 202108. Documento el proceso experimental y separo la entrega de competencia de una alternativa posterior, solicitada para evaluación fuera de competencia.

## Recetas congeladas

| Familia | Entrega | Alternativa posterior |
|---|---:|---:|
| EPIC | 25% | 25% |
| INTRAMES64 | 25% | 20% |
| Fijo 3000 | 50% | 10% |
| Estadística Clásica | OFF | 30% |
| SIN3 | OFF | 15% |

Ambos ensambles utilizan rankings y seleccionan 11.000 clientes. Entrené 579 modelos para la entrega y 32 de SIN3 después de la competencia. El ensamble original usa 323 modelos; el alternativo, 483. Coinciden 10.448 clientes. Los 552 restantes cambian. La ganancia del alternativo está pendiente de evaluación docente; no es un resultado de competencia.

## Cómo revisar el trabajo

- [Notebook](DMEyF_Baranek.ipynb): proceso, BO, selectores ON/OFF, validación, curvas y ensambles.
- [Configuraciones](config/ensambles.json) y [registro de experimentos](resultado/registro_experimentos.csv).
- [Parámetros efectivos](datos/hiperparametros_efectivos.json), [semillas](datos/semillas_efectivas.json), [metadatos de los 579 modelos](datos/metadatos_579_modelos.csv) y registros BO [230047](datos/BO_230047_registro.json), [230063](datos/BO_230063_registro.tsv).
- [SIN3 posterior](fuentes/sin3_agosto/README.md): parámetros y protocolo.
- [Validación histórica](resultado/validacion_historica.csv), curvas [mayo](resultado/curvas_202105.png) y [junio](resultado/curvas_202106.png).
- [Auditoría de ambos ensambles](resultado/auditoria_ensambles.json).

## Reproducción

El repositorio público contiene código y resultados agregados, no datos bancarios, scores individuales ni identificadores de clientes. El paquete de acceso restringido que acompaña la entrega contiene los archivos necesarios para ejecutar la notebook completa y verificar los hashes originales de las fuentes. Descomprimirlo en una carpeta local independiente; no subirlo al repositorio público.

Desde la carpeta del paquete completo: `python -m pip install -r requirements.txt`, luego `python reproducir_ensambles.py` o abrir la notebook y ejecutar todas las celdas en modo `predicciones`. Seleccionar `ESCENARIO = 'alternativo'` para reproducir la receta posterior; `explorar` permite cambiar los switches y pesos de las familias con scores disponibles. Los archivos de referencia se usan para verificar, no para seleccionar clientes.

La ejecución desde scores está verificada: original byte por byte, alternativo mismo conjunto de clientes (orden no idéntico). Para reentrenar, colocar el crudo original en `datos_crudos/competencia_02_crudo.csv.gz`, disponer de Linux, R 4.6.1, LightGBM 4.7.0.99 y memoria comparable a las máquinas originales (128 GiB). La reejecución integral desde datos crudos y la repetición de ambas BO no están certificadas. No todas las variantes históricas tienen vectores de agosto; no sustituyo una familia por otra. El alcance de cada variante consta en el registro de experimentos.
