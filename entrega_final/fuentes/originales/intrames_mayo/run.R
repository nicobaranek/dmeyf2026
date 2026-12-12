source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
# Paired screening: identical frozen parameters, sampling and 32 seeds in both arms.
# This is NOT a new BO, nor an exact replication of the group's baseline.
src<-verify_mayo()
base<-file.path(ROOT,'resultados');dir.create(base,showWarnings=FALSE,recursive=TRUE)
writeLines(capture.output(sessionInfo()),file.path(base,'sessionInfo.txt'))
for(arm in c('sin_internet','intrames78')) {
 r<-file.path(base,arm);dir.create(r,showWarnings=FALSE);setwd(r)
 RUN_CONTEXT<-digest(list(task='INTRAMES78_MAYO_PAREADO_V1',arm=arm,source=src,
 dataset=readLines(file.path(ROOT,'dataset_SHA256.txt')),code=readLines(file.path(PKG,'SHA256SUMS')),version=as.character(packageVersion('lightgbm'))),algo='sha256')
 if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
 atomic_rds(RUN_CONTEXT,'context.rds');atomic_rds(src,'fuente_verificada.rds')
 if(file.exists('COMPLETADO.txt'))next
 a<-prepare_data(202105L,202103L,arm=='intrames78')
 if(arm=='sin_internet')stopifnot(identical(a$features,src$features))
 dataset_train_final<-a$train;campos_buenos<-a$features
 Sys.setenv(WALK_IO=file.path(ROOT,'datasets_bin',arm));.phase<-new.env(parent=emptyenv())
 p<-train_component(src$params,'FINAL',32L,a$X)
 out<-copy(a$ids);out[,prob:=p];atomic_table(out,'predicciones.tsv')
 atomic_table(metric(a$ids,p,arm),'metricas.tsv')
 writeLines('OK','COMPLETADO.txt');rm(a,dataset_train_final);gc()
}
setwd(base)
x<-fread('sin_internet/predicciones.tsv');y<-fread('intrames78/predicciones.tsv')
setorder(x,numero_de_cliente);setorder(y,numero_de_cliente)
stopifnot(identical(x$numero_de_cliente,y$numero_de_cliente),identical(x$clase_ternaria,y$clase_ternaria))
stopifnot(all(x$foto_mes==202105L),identical(x$foto_mes,y$foto_mes))
cat('DELTA_PROB_MAX',max(abs(x$prob-y$prob)),'\n')
res<-rbindlist(lapply(c(0,.5,1),function(w)metric(x,(1-w)*x$prob+w*y$prob,paste0('peso_intrames_',w))))
atomic_table(res,'comparacion.tsv');print(res)
writeLines('Mayo: 32 semillas pareadas; HP efectivos de EPIC mayo (BO enero/marzo); final hasta marzo. Mezcla 50/50 predefinida. Principal env11000. Maximos exploratorios; hipotesis elegida mirando junio.','PROTOCOLO.txt')
writeLines('OK','COMPLETADO.txt')
