source_root<-function(month) {
 stopifnot(month %in% c(202105L,202106L))
 if(month==202105L)'/home/ds/epic_intrames_mayo_v1' else '/home/ds/epic_intrames78_v1'
}
verify_control<-function(month) {
 root<-source_root(month);dir<-file.path(root,'resultados');arm<-file.path(dir,'sin_internet')
 stopifnot(file.exists(file.path(dir,'COMPLETADO.txt')),file.exists(file.path(arm,'COMPLETADO.txt')),
 jsonlite::fromJSON(file.path(root,'estado.json'))$exit_code==0)
 # Verify that preprocessing, sampling and seed generation are the same code as control.
 stopifnot(identical(digest(file=file.path(root,'paquete/features.R'),algo='sha256'),digest(file=file.path(PKG,'features.R'),algo='sha256')))
 definitions<-function(path) {
  expr<-parse(file=path);out<-list()
  for(e in expr)if(is.call(e) && identical(e[[1L]],as.name('<-')) && is.symbol(e[[2L]]))out[[as.character(e[[2L]])]]<-e[[3L]]
  out
 }
 olddefs<-definitions(file.path(root,'paquete/common.R'));newdefs<-definitions(file.path(PKG,'common.R'))
 for(n in c('generate_primes','seeds','prepare_data','train_component'))stopifnot(!is.null(olddefs[[n]]),identical(olddefs[[n]],newdefs[[n]]))
 # Full model hashes, effective parameters, version and same 32 seeds.
 text<-paste(readLines(file.path(dir,'sessionInfo.txt')),collapse=' ')
 stopifnot(paste0('lightgbm_',as.character(packageVersion('lightgbm'))) %in% strsplit(text,'[[:space:]]+')[[1]])
 files<-sort(list.files(file.path(arm,'FINAL'),pattern='[.]txt[.]rds$',full.names=TRUE));stopifnot(length(files)==32L)
 ms<-lapply(files,function(f) {m<-readRDS(f);stopifnot(identical(m$sha,digest(file=sub('[.]rds$','',f),algo='sha256')));m})
 params<-ms[[1]]$params;params$seed<-NULL
 for(m in ms) {q<-m$params;q$seed<-NULL;stopifnot(identical(q,params))}
 actual<-vapply(ms,function(m)as.integer(m$params$seed),integer(1));stopifnot(setequal(actual,seeds(32L)),!anyDuplicated(actual),isTRUE(params$deterministic))
 model<-file.path(arm,'FINAL',paste0('modelo_',seeds(1L),'.txt'))
 line<-grep('^feature_names=',readLines(model,n=40L),value=TRUE);stopifnot(length(line)==1L)
 features<-strsplit(sub('^feature_names=','',line),' ',fixed=TRUE)[[1]]
 stopifnot(sum(grepl('_lag12$',features))==151L,sum(grepl('_delta12$',features))==151L,!any(grepl('^internet($|_)|^fe_b',features)))
 pred<-fread(file.path(arm,'predicciones.tsv'))
 stopifnot(all(c('numero_de_cliente','foto_mes','clase_ternaria','prob') %in% names(pred)),all(pred$foto_mes==month),!anyDuplicated(pred$numero_de_cliente),nrow(pred)>=15000L,
 !anyNA(pred$clase_ternaria),all(is.finite(pred$prob)),all(pred$prob>=0 & pred$prob<=1))
 hashes<-setNames(vapply(ms,function(m)m$sha,character(1)),basename(files))
 list(params=params,features=features,root=root,arm=arm,pred=pred,hashes=hashes,
 prediction_sha=digest(file=file.path(arm,'predicciones.tsv'),algo='sha256'),dataset_sha=strsplit(readLines(file.path(root,'dataset_SHA256.txt')),' +')[[1]][1])
}
check_control_predictions<-function(a,src) {
 stopifnot(identical(a$features,src$features),nrow(a$X)==nrow(a$ids))
 pos<-match(a$ids$numero_de_cliente,src$pred$numero_de_cliente)
 stopifnot(!anyNA(pos),nrow(a$ids)==nrow(src$pred),!anyDuplicated(pos),
 identical(as.character(a$ids$clase_ternaria),as.character(src$pred$clase_ternaria[pos])),identical(as.integer(a$ids$foto_mes),as.integer(src$pred$foto_mes[pos])))
 acc<-numeric(nrow(a$X))
 for(seed in seeds(32L)) {
  model<-lgb.load(file.path(src$arm,'FINAL',paste0('modelo_',seed,'.txt')))
  acc<-acc+predict(model,a$X);rm(model);gc()
 }
 acc<-acc/32L;delta<-max(abs(acc-src$pred$prob[pos]));cat('CONTROL_REPRODUCIDO max_abs=',format(delta,digits=17),'\n')
 stopifnot(is.finite(delta),delta<1e-12)
 acc
}
remove_lag12<-function(a) {
 drop<-grep('_(lag12|delta12)$',a$features,value=TRUE)
 stopifnot(length(drop)>0L,length(drop)%%2L==0L)
 keep<-a$features[!a$features %in% drop]
 stopifnot(identical(colnames(a$X),a$features),all(drop %in% names(a$train)))
 a$train[, (drop):=NULL];a$X<-a$X[,keep,drop=FALSE];a$features<-keep;a$removed<-drop
 stopifnot(!any(grepl('_(lag12|delta12)$',names(a$train))),identical(colnames(a$X),keep))
 a
}
