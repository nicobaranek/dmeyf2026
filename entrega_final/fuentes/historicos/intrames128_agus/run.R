source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
month<-as.integer(commandArgs(TRUE)[1]);stopifnot(month %in% c(202105L,202106L))
source_dir<-if(month==202105L) '/home/ds/epic_walk_mayo_v1/resultados/walk_mayo_230047' else '/home/ds/epic_run/resultados/sin_internet_230047'
src<-verify_source(source_dir,'modelitos',128L)
r<-file.path(ROOT,'resultados',as.character(month));dir.create(r,recursive=TRUE,showWarnings=FALSE);setwd(r)
if(file.exists('COMPLETADO.txt'))quit(status=0)
RUN_CONTEXT<-digest(list(task='INTRAMES128_AGUS_V1',month=month,source=src,dataset=readLines(file.path(ROOT,'dataset_SHA256.txt')),code=readLines(file.path(PKG,'SHA256SUMS'))),algo='sha256')
if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
atomic_rds(RUN_CONTEXT,'context.rds');atomic_rds(src,'fuente.rds');writeLines(capture.output(sessionInfo()),'sessionInfo.txt')
a<-prepare_data(month,if(month==202105L)202103L else 202104L,TRUE)
stopifnot(length(a$features)==1605L,all(src$features %in% a$features),length(src$features)==1059L)
atomic_table(data.table(feature=a$features),'features.tsv')
dataset_train_final<-a$train;campos_buenos<-a$features
Sys.setenv(WALK_IO=file.path(ROOT,'datasets_bin',as.character(month)));.phase<-new.env(parent=emptyenv())
p<-train_component(src$params,'FINAL',128L,a$X)
out<-copy(a$ids);out[,prob_intrames:=p]
# Evaluate the original EPIC models on the same rows, retaining original feature order.
Xbase<-a$X[,src$features,drop=FALSE];acc<-numeric(nrow(Xbase))
fs<-sort(list.files(file.path(source_dir,'modelitos'),pattern='[.]txt$',full.names=TRUE));stopifnot(length(fs)==128L)
for(ff in fs) {model<-lgb.load(ff);pp<-predict(model,Xbase);stopifnot(all(is.finite(pp)),all(pp>=0 & pp<=1));acc<-acc+pp;rm(model,pp);gc()}
out[,prob_epic:=acc/128];atomic_table(out,'predicciones.tsv')
# Retain first 32 seeds for a directly nested 32 vs 128 comparison.
pp32<-Reduce('+',lapply(seeds(32),function(s)readRDS(file.path('FINAL',paste0('pred_',s,'.rds')))))/32
out[,prob_intrames32:=pp32];atomic_table(out,'predicciones.tsv')
res<-rbindlist(list(metric(out,out$prob_epic,'EPIC128'),metric(out,p,'intrames128'),metric(out,pp32,'intrames32'),metric(out,(out$prob_epic+p)/2,'EPIC128_intrames128_50_50'),metric(out,(out$prob_epic+pp32)/2,'EPIC128_intrames32_50_50')))
atomic_table(res,'comparacion.tsv');print(res)
atomic_rds(list(future=month,train_hasta=if(month==202105L)202103L else 202104L,primigenia=230047L,n=128L,BO_nueva=FALSE),'protocolo.rds')
writeLines('OK','COMPLETADO.txt')
