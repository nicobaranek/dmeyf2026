# EPIC sin internet — 230047

Preparado el 6-diciembre-2026 para la segunda competencia de los jueves.

## Experimento
Origen: germandasr/DMEyF_Exp_Colaborativos, commit 31846472f9d533ce0b9921fe12ac8e4435864fd4.
Misma configuracion estadistica que el control auditado. Se elimina `internet` inmediatamente despues de leer el dataset etiquetado, antes de dataquality y feature engineering: se excluyen tambien sus derivados. Se conservan tmobile_app y cmobile_app_trx. No es simplemente borrar una columna al final. Referencia reportada por Gustavo para esta variante: ganancia_max=507.122115384615; no es resultado nuestro.
Primigenia 230047; undersampling 0.10; BO 8+10 evaluaciones, ksemillerio=32, kmaldicion=3; finales=128; num_threads=6; deterministic=TRUE. BO train 201901–202102, valida 202104; final train hasta 202104 y evalua 202106. Aun NO genera el submit de agosto.

## Destino y credito
Proyecto/cuenta son obligatorios: no se asume que proyectoagus sea agus-demo. Saldo y prueba gratuita deben verificarse en consola. `billingEnabled` no demuestra que exista credito. El launcher exige saldo observado >=100 USD como filtro conservador, NO como estimacion de costo ni garantia de saldo. No activa Upgrade. El corte es de 6 horas por defecto (maximo 12); almacenamiento puede seguir consumiendo credito al apagar.
La VM y su bucket son nuevos y aislados. No se modifican Cloud Run, Firestore ni las maquinas existentes. Cuenta de servicio dedicada con acceso solo al bucket nuevo. No se copian datos del estudio.

## Uso
1. Subir el ZIP y extraerlo en Cloud Shell de la cuenta de destino.
2. `python3 launch.py --project ID_REAL --account CORREO_REAL` solo hace prechecks.
3. Tras verificar saldo, agregar `--launch --free-trial-confirmed --credit-usd SALDO_REAL`.
4. `python3 status.py` consulta avance.
No ejecutar los textos ID_REAL, CORREO_REAL, SALDO_REAL literalmente.

Requiere Compute Engine habilitado, permisos para crear VM/bucket/cuenta de servicio y usar esa cuenta; acceso de lectura del usuario a la imagen y al dataset de EXP. Si los prechecks fallan por acceso, conceder solo ese acceso desde el proyecto fuente antes del lanzamiento. No se conceden permisos automaticamente en EXP. Se puede indicar --image-project, --image y --dataset de otra copia verificada.

## Recuperacion
Snapshots cada cinco minutos en el bucket nuevo, con SHA256, codigo, YAML, modelos, evaluaciones y registro. Reinicio de R ante error hasta tres intentos, reutilizando checkpoints verificables. AutomaticRestart de Compute Engine cubre fallos de infraestructura elegibles; no reenciende una VM parada manualmente ni despues del corte de presupuesto. El startup comprueba la fecha limite antes de entrenar. La recuperacion de BO no garantiza repetir la trayectoria de una ejecucion ininterrumpida. No se cambian versiones sobre una corrida viva.
Los cambios de recuperacion son los mismos que en el control. Existe antecedente de segfault de LightGBM en ese entorno; este paquete no afirma resolverlo.

## Validacion
Comparacion automatizada del YAML contra control salvo exp_name/tratamiento; codigo contra control salvo tratamiento/lista de exclusion/guardia. Pruebas de cuotas y bloqueo de lanzamiento sin credito, compilacion Python y sintaxis Bash. Sin ejecucion real en GCP ni entrenamiento R local durante preparacion. El test de recuperacion se ejecuta tambien dentro de la VM.

## Archivos
Guardar campana.json generado: identifica exactamente VM, bucket, deadline y cuenta. No borrarlo para repetir. Ante lanzamiento incierto consultar estado antes de crear recursos nuevamente.
