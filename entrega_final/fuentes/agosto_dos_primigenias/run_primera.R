source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
# Freeze the two effective parameter sets of successful runs, never retune on August.
epic<-verify_source('/home/ds/epic_run/resultados/sin_internet_230047','modelitos',128L)
r<-file.path(ROOT,'resultados','primigenia_230047');dir.create(r,showWarnings=FALSE,recursive=TRUE);setwd(r)
atomic_rds(list(epic=epic),'fuentes_verificadas.rds')
RUN_CONTEXT<-digest(list(task='AGOSTO_V1',source=epic,
 dataset=readLines(file.path(ROOT,'dataset_SHA256.txt')),code=readLines(file.path(PKG,'SHA256SUMS')),version=as.character(packageVersion('lightgbm'))),algo='sha256')
if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
atomic_rds(RUN_CONTEXT,'context.rds');writeLines(capture.output(sessionInfo()),'sessionInfo.txt')
a<-prepare_data(202108L,202106L,FALSE)
stopifnot(identical(a$features,epic$features))
dataset_train_final<-a$train;campos_buenos<-a$features
atomic_table(data.table(feature=campos_buenos),'features.tsv')
atomic_table(a$ids[,.(numero_de_cliente,foto_mes)],'universo_agosto.tsv')
atomic_rds(list(train_hasta=202106L,prediccion=202108L,seed=230047,undersampling=.1,filas_train=nrow(a$train)), 'protocolo.rds')
p<-train_component(epic$params,'EPIC',128L,a$X)
out<-a$ids[,.(numero_de_cliente,foto_mes)];out[,prob_epic:=p]
atomic_table(out,'predicciones_agosto.tsv')
export_ids(out,p,11000L,'CANDIDATO_EPIC_11000.txt')
writeLines('Respaldo provisional. Corte 11000 predefinido; falta decidir mezcla y corte. No enviado.','CANDIDATO_LEEME.txt')
writeLines('OK','PRIMERA_COMPLETA.txt')
