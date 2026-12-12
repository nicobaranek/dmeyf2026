# Compare equal-sized seed ensembles; never interpret AUC128 vs GAN32 as a paired test.
src<-'/home/ds/epic_intrames_mayo_v1/resultados/sin_internet'
stopifnot(file.exists(file.path(src,'COMPLETADO.txt')),PARAM$hyperparametertuning$metrica=='auc')
control<-fread(file.path(src,'predicciones.tsv'))
ids<-copy(tb_prediccion[,.(numero_de_cliente,foto_mes,clase_ternaria)])
stopifnot(!anyDuplicated(ids$numero_de_cliente),!anyDuplicated(control$numero_de_cliente),all(ids$foto_mes==202105L))
ix<-match(ids$numero_de_cliente,control$numero_de_cliente)
stopifnot(nrow(ids)==nrow(control),!anyNA(ix),identical(as.integer(ids$foto_mes),as.integer(control$foto_mes[ix])),identical(as.character(ids$clase_ternaria),as.character(control$clase_ternaria[ix])))
for(sem in PARAM$semillas_final[1:32]) {
 f<-file.path(src,'FINAL',paste0('modelo_',sem,'.txt'));m<-readRDS(paste0(f,'.rds'))
 stopifnot(identical(m$sha,digest::digest(file=f,algo='sha256')),m$params$seed==sem)
}
it<-tb_bayesiana[1,iter];cols<-paste0('iter',it,'_sem',PARAM$semillas_final)
stopifnot(length(cols)==128L,all(cols %in% names(tb_prediccion)))
stopifnot(identical(campos_buenos,strsplit(sub('^feature_names=','',grep('^feature_names=',readLines(file.path(src,'FINAL',paste0('modelo_',PARAM$semillas_final[1],'.txt'))),value=TRUE)),' ',fixed=TRUE)[[1]]))
p32<-rowMeans(tb_prediccion[,..cols][,1:32]);p128<-rowMeans(tb_prediccion[,..cols]);pgan<-control$prob[ix]
dir.create('salidas',showWarnings=FALSE)
res<-list()
for(w in c(0,.5,1)) {
 p<-(1-w)*pgan+w*p32
 name<-paste0('peso_AUC32_',w)
 res[[name]]<-metric_walk(ids,p,name)
 t<-copy(ids);set(t,j='prob',value=p);setorder(t,-prob,numero_de_cliente)
 t[,envios:=seq_len(.N)];t[,ganancia:=cumsum(ifelse(clase_ternaria=='BAJA+2',1.0725,-.0275))]
 atomic_table(t,paste0('salidas/curva_',name,'.tsv'))
}
res[['auc128']]<-metric_walk(ids,p128,'AUC128_no_pareado_con_control32')
out<-copy(ids);out[,`:=`(prob_gan32=pgan,prob_auc32=p32,prob_auc128=p128)]
atomic_table(out,'salidas/predicciones_auc_mayo.tsv')
atomic_table(rbindlist(res),'salidas/comparacion_auc_mayo.tsv')
atomic_rds(list(config=config,seeds=PARAM$semillas_final,control_sha=digest::digest(file=file.path(src,'predicciones.tsv'),algo='sha256'),auc_definition='rank average ties; target BAJA+1 or BAJA+2',nota='Mayo es validacion adicional ya explorada; no holdout virgen. Control32 misma primigenia y protocolo; HP seleccionados por BO distinta.'),'salidas/protocolo.rds')
print(rbindlist(res))
writeLines(format(Sys.time(),tz='UTC'),'COMPLETADO.txt.tmp');stopifnot(file.rename('COMPLETADO.txt.tmp','COMPLETADO.txt'))
