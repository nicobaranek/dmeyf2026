source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
component<-Sys.getenv('COMPONENT');stopifnot(component %in% c('control','intrames','avg'))
src<-readRDS(file.path(ROOT,'fuente.rds'));params<-src$params
r<-file.path(ROOT,'resultados');dir.create(r,recursive=TRUE,showWarnings=FALSE);setwd(r)
if(file.exists('COMPLETADO_32.txt'))quit(status=0)
RUN_CONTEXT<-digest(list(task='AGOSTO_PARALELO_V1',component=component,params=params,source=src,dataset=readLines(file.path(ROOT,'dataset_SHA256.txt')),code=readLines(file.path(PKG,'SHA256SUMS')),version=as.character(packageVersion('lightgbm'))),algo='sha256')
if(file.exists('context.rds'))stopifnot(identical(readRDS('context.rds'),RUN_CONTEXT))
atomic_rds(RUN_CONTEXT,'context.rds');writeLines(capture.output(sessionInfo()),'sessionInfo.txt')
a<-prepare_data(202108L,202106L,switch(component,control=FALSE,intrames='intrames',avg='avg'))
stopifnot(nrow(a$ids)==164647L,all(is.na(a$ids$clase_ternaria)),identical(a$features,src$features))
atomic_table(data.table(feature=a$features),'features.tsv')
dataset_train_final<-a$train;campos_buenos<-a$features
Sys.setenv(WALK_IO=file.path(ROOT,'datasets_bin'));.phase<-new.env(parent=emptyenv())
acc<-numeric(nrow(a$ids));count<-0L;last_seconds<-180
limit<-as.numeric(as.POSIXct(Sys.getenv('DEADLINE'),format='%Y-%m-%dT%H:%M:%SZ',tz='UTC'))-600
stopifnot(is.finite(limit))
export<-function() {
 if(count==0L)return(invisible(NULL))
 out<-a$ids[,.(numero_de_cliente,foto_mes)];out[,prob:=acc/count]
 out[,n_modelos:=count];out[,componente:=component]
 name<-paste0(component,'_predicciones_',count,'.tsv')
 atomic_table(out,file.path(ROOT,'salidas',name))
 atomic_rds(list(component=component,n=count,semillas=seeds(32)[seq_len(count)],params=params,train_hasta=202106L,future=202108L,source=src$source),file.path(ROOT,'salidas',paste0(component,'_protocolo_',count,'.rds')))
 cat('PREDICCIONES_EXPORTADAS ',name,'\n');flush.console()
}
for(sem in seeds(32)) {
 file<-file.path('FINAL',paste0('modelo_',sem,'.txt'))
 cached<-file.exists(file)&&file.exists(paste0(file,'.rds'))
 if(!cached && limit-as.numeric(Sys.time())<max(300,last_seconds*1.5+120)) {export();writeLines('Tiempo reservado para respaldo','PARCIAL_POR_TIEMPO.txt');quit(status=0)}
 begin<-proc.time()[[3]];p<-params;p$seed<-sem
 model<-load_or_train(NULL,p,'FINAL',file)
 prob<-predict(model,a$X);stopifnot(length(prob)==nrow(a$ids),all(is.finite(prob)),all(prob>=0 & prob<=1))
 atomic_rds(prob,file.path('FINAL',paste0('pred_',sem,'.rds')))
 acc<-acc+prob;count<-count+1L
 if(!cached)last_seconds<-proc.time()[[3]]-begin
 rm(model,prob);gc();bitacora(paste('FINAL SEMILLA_COMPLETA',sem,'TOTAL',count))
 if(count%%8L==0L)export()
}
stopifnot(count==32L);writeLines('OK','COMPLETADO_32.txt')
