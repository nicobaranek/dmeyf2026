source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
month<-202106L
source_dir<-'/home/ds/epic_run/resultados/sin_internet_230047'
src<-verify_source(source_dir,'modelitos',128L)
r<-file.path(ROOT,'resultados',as.character(month));dir.create(r,recursive=TRUE,showWarnings=FALSE);setwd(r)
if(file.exists('COMPLETADO.txt'))quit(status=0)
RUN_CONTEXT<-digest(list(task='CLASICA_IC95_PROPIA_V1',source=src,dataset=readLines(file.path(ROOT,'dataset_SHA256.txt')),code=readLines(file.path(PKG,'SHA256SUMS'))),algo='sha256')
if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
atomic_rds(RUN_CONTEXT,'context.rds');atomic_rds(src,'fuente.rds');writeLines(capture.output(sessionInfo()),'sessionInfo.txt')
a<-prepare_data(month,202104L,TRUE)
stopifnot(length(a$features)==1512L,all(src$features %in% a$features),length(src$features)==1059L)
atomic_table(data.table(feature=a$features),'features.tsv')
dataset_train_final<-a$train;campos_buenos<-a$features
Sys.setenv(WALK_IO=file.path(ROOT,'datasets_bin',as.character(month)));.phase<-new.env(parent=emptyenv())
p<-train_component(src$params,'FINAL',32L,a$X)
out<-copy(a$ids);out[,prob_clasica32:=p]
Xbase<-a$X[,src$features,drop=FALSE];acc<-numeric(nrow(Xbase));used<-integer()
fs<-list.files(file.path(source_dir,'modelitos'),pattern='[.]txt[.]rds$',full.names=TRUE)
for(ff in fs) {
 md<-readRDS(ff);if(!(md$params$seed %in% seeds(32)))next
 model<-lgb.load(sub('[.]rds$','',ff));pp<-predict(model,Xbase)
 stopifnot(all(is.finite(pp)),all(pp>=0 & pp<=1));acc<-acc+pp;used<-c(used,md$params$seed);rm(model,pp);gc()
}
stopifnot(length(used)==32L,setequal(used,seeds(32)))
out[,prob_epic32:=acc/32];atomic_table(out,'predicciones.tsv')
res<-rbindlist(list(metric(out,out$prob_epic32,'EPIC32'),metric(out,p,'CLASICA_IC95_32'),metric(out,(out$prob_epic32+p)/2,'EPIC_CLASICA_50_50')))
atomic_table(res,'comparacion.tsv');print(res)
atomic_rds(list(future=month,train_hasta=202104L,primigenia=230047L,n=32L,BO_nueva=FALSE,definition='Variante propia: media y IC95 Student, historia anterior, NA ignorados, CI NA con n<2; sin lags de nuevas features'),'protocolo.rds')
writeLines('OK','COMPLETADO.txt')
