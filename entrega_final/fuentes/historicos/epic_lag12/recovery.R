atomic_rds<-function(x,path) {dir.create(dirname(path),recursive=TRUE,showWarnings=FALSE);saveRDS(x,paste0(path,'.tmp'));readRDS(paste0(path,'.tmp'));stopifnot(file.rename(paste0(path,'.tmp'),path))}
atomic_table<-function(x,path) {data.table::fwrite(x,paste0(path,'.tmp'),sep='\t');stopifnot(file.rename(paste0(path,'.tmp'),path))}
model_key<-function(params,phase) digest::digest(list(context=RUN_CONTEXT,phase=phase,params=params),algo='sha256')
objective_key<-function(xs) {k<-sort(c('learning_rate','min_sum_hessian_in_leaf_log'));v<-setNames(vapply(k,function(n)as.numeric(xs[[n]]),numeric(1)),k);digest::digest(list(context=RUN_CONTEXT,xs=v),algo='sha256')}
restore_objective_log<-function() {
 fs<-list.files('cache_objectives',pattern='[.]rds$',full.names=TRUE)
 if(length(fs)) {t<-data.table::rbindlist(lapply(fs,readRDS),fill=TRUE);data.table::setorder(t,iter);stopifnot(!anyDuplicated(t$iter));atomic_table(t,'BO_log.txt')}
}
.phase<-new.env(parent=emptyenv())
load_or_train<-function(data,params,phase,file=NULL) {
 key<-model_key(params,phase)
 if(is.null(file))file<-file.path('cache_BO',paste0(key,'.txt'))
 dir.create(dirname(file),recursive=TRUE,showWarnings=FALSE)
 meta<-paste0(file,'.rds')
 if(file.exists(file) && file.exists(meta)) {
  m<-readRDS(meta)
  stopifnot(identical(m$key,key),identical(m$sha,digest::digest(file=file,algo='sha256')))
  return(lgb.load(file))
 }
 # Each phase has exactly one persistent binning lineage, including after restart.
 io<-Sys.getenv('WALK_IO','/home/ds/epic_walk_mayo_v1/datasets_bin');dir.create(io,recursive=TRUE,showWarnings=FALSE)
 raw<-file.path(io,paste0(phase,'.rds'));bin<-file.path(io,paste0(phase,'.bin'));state<-paste0(bin,'.rds')
 if(!exists(phase,.phase,inherits=FALSE)) {
  t<-if(phase=='BO')dataset_train else dataset_train_final
  z<-list(matrix=data.matrix(t[training==1L,campos_buenos,with=FALSE]),label=t[training==1L,clase01])
  input<-digest::digest(z,algo='sha256')
  if(file.exists(state)) {
   st<-readRDS(state);stopifnot(identical(st$input,input),identical(st$context,RUN_CONTEXT),identical(st$sha,digest::digest(file=bin,algo='sha256')))
  } else {saveRDS(z,raw,compress=FALSE);unlink(bin)}
  assign(phase,input,.phase);rm(z,t);gc()
 }
 mode<-if(file.exists(state))'binary' else 'raw'
 req<-list(mode=mode,data=if(mode=='binary')bin else raw,binary=bin,params=params,phase=phase,
  output=normalizePath(dirname(file),mustWork=TRUE) |> file.path(paste0(basename(file),'.tmp')),
  progress=file.path(getwd(),'entrenando.json'),libs=.libPaths(),version=as.character(packageVersion('lightgbm')))
 request<-file.path(io,'request.rds');saveRDS(req,request)
 child<-Sys.getenv('WALK_CHILD','/home/ds/epic_walk_mayo_v1/paquete/child.R')
 log<-paste0(file,'.child.log')
 code<-system2(Sys.getenv('WALK_RSCRIPT',file.path(R.home('bin'),'Rscript')),c(shQuote(child),shQuote(request)),stdout=log,stderr=log,timeout=5400)
 if(code!=0L || !file.exists(req$output)) stop(paste('ENTRENAMIENTO_HIJO_FALLO',phase,params$seed,'codigo',code,'ver',log))
 if(mode=='raw') atomic_rds(list(input=get(phase,.phase),context=RUN_CONTEXT,sha=digest::digest(file=bin,algo='sha256'),seed=params$seed),state)
 stopifnot(file.rename(req$output,file))
 if(mode=='raw') unlink(raw)
 atomic_rds(list(key=key,sha=digest::digest(file=file,algo='sha256'),params=params,phase=phase,binary_sha=digest::digest(file=bin,algo='sha256')),meta)
 cat('CHECKPOINT_GUARDADO ',phase,' ',params$seed,'\n',sep='');flush.console()
 lgb.load(file)
}
