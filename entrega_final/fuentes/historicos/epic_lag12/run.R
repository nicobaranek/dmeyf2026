source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
base<-file.path(ROOT,'resultados');dir.create(base,showWarnings=FALSE,recursive=TRUE)
writeLines(capture.output(sessionInfo()),file.path(base,'sessionInfo.txt'))
all_results<-list()
for(month in c(202105L,202106L)) {
 src<-verify_control(month)
 current_sha<-strsplit(readLines(file.path(ROOT,'dataset_SHA256.txt')),' +')[[1]][1]
 stopifnot(identical(current_sha,src$dataset_sha))
 r<-file.path(base,as.character(month));dir.create(r,showWarnings=FALSE);setwd(r)
 RUN_CONTEXT<-digest(list(task='EPIC_LAG12_PAREADO_V1',month=month,source=src[c('params','features','hashes','prediction_sha','dataset_sha')],
 code=readLines(file.path(PKG,'SHA256SUMS')),version=as.character(packageVersion('lightgbm'))),algo='sha256')
 if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
 atomic_rds(RUN_CONTEXT,'context.rds');atomic_rds(src[c('params','features','hashes','prediction_sha','dataset_sha')],'fuente_verificada.rds')
 if(!file.exists('COMPLETADO.txt')) {
  a<-prepare_data(month,if(month==202105L)202103L else 202104L,FALSE)
  control<-check_control_predictions(a,src)
  a<-remove_lag12(a);stopifnot(length(a$removed)==302L,length(a$features)==757L)
  writeLines(a$removed,'columnas_eliminadas.txt');writeLines(a$features,'columnas_finales.txt')
  dataset_train_final<-a$train;campos_buenos<-a$features
  Sys.setenv(WALK_IO=file.path(ROOT,'datasets_bin',as.character(month)));.phase<-new.env(parent=emptyenv())
  p<-train_component(src$params,'SIN12',32L,a$X)
  out<-copy(a$ids);set(out,j='prob_con12',value=control);set(out,j='prob_sin12',value=p);atomic_table(out,'predicciones.tsv')
  res<-rbindlist(lapply(c(0,.5,1),function(w)metric(a$ids,(1-w)*control+w*p,paste0('peso_sin12_',w))))
  res[,foto_mes:=month];res[,delta_env11000:=env11000-env11000[1L]];atomic_table(res,'comparacion.tsv');print(res)
  writeLines('OK','COMPLETADO.txt');rm(a,dataset_train_final,src);gc()
 }
 all_results[[as.character(month)]]<-fread('comparacion.tsv')
}
setwd(base);res<-rbindlist(all_results);atomic_table(res,'comparacion.tsv');print(res)
writeLines('EPIC sin internet: con vs sin lag/delta12, mismos HP por mes y 32 semillas. Principal env11000, cortes vecinos secundarios. Mezcla 50/50 predefinida. Sin nueva BO. Junio usa HP recuperados de sin3; mayo usa BO enero/marzo. NO compara optimos independientes. Pruebas retrospectivas; no tocar agosto.','PROTOCOLO.txt')
writeLines('OK','COMPLETADO.txt')
