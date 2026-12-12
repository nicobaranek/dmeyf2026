atomic_rds <- function(x,path) {
 dir.create(dirname(path),recursive=TRUE,showWarnings=FALSE)
 tmp <- paste0(path,'.tmp');saveRDS(x,tmp)
 readRDS(tmp)
 stopifnot(file.rename(tmp,path))
}
atomic_table <- function(x,path) {
 data.table::fwrite(x,paste0(path,'.tmp'),sep='\t')
 stopifnot(file.rename(paste0(path,'.tmp'),path))
}
model_key <- function(params,phase) digest::digest(list(context=RUN_CONTEXT,phase=phase,params=params),algo='sha256')
load_or_train <- function(data,params,phase,file=NULL) {
 key <- model_key(params,phase)
 if(is.null(file)) file <- file.path('cache_BO',paste0(key,'.txt'))
 meta <- paste0(file,'.rds')
 if(file.exists(file) && file.exists(meta)) {
  m <- readRDS(meta)
  if(identical(m$key,key) && identical(m$sha,digest::digest(file=file,algo='sha256'))) {
   model <- lgb.load(file)
   cat('CHECKPOINT_REUTILIZADO ',phase,' ',params$seed,'\n',sep='')
   return(model)
  }
 }
 inicio <- proc.time()[[3]]
 model <- lgb.train(data=data,param=params)
 dir.create(dirname(file),recursive=TRUE,showWarnings=FALSE)
 lgb.save(model,filename=paste0(file,'.tmp'))
 check <- lgb.load(paste0(file,'.tmp'));rm(check)
 stopifnot(file.rename(paste0(file,'.tmp'),file))
 atomic_rds(list(key=key,sha=digest::digest(file=file,algo='sha256'),params=params,
   seconds=proc.time()[[3]]-inicio,phase=phase,utc=format(Sys.time(),tz='UTC')),meta)
 cat('CHECKPOINT_GUARDADO ',phase,' ',params$seed,'\n',sep='')
 flush.console()
 return(model)
}
restore_objective_log <- function() {
 files <- list.files('cache_objectives',pattern='[.]rds$',full.names=TRUE)
 if(length(files)) {
  tab <- data.table::rbindlist(lapply(files,readRDS),fill=TRUE)
  data.table::setorder(tab,iter)
  stopifnot(!anyDuplicated(tab$iter))
  atomic_table(tab,'BO_log.txt')
 }
}

# Normaliza representacion sin redondear ni cambiar hiperparametros.
objective_key <- function(xs) {
  k <- sort(c('learning_rate','min_sum_hessian_in_leaf_log'))
  stopifnot(all(k %in% names(xs)))
  v <- setNames(vapply(k,function(n) as.numeric(xs[[n]]),numeric(1)),k)
  digest::digest(list(context=RUN_CONTEXT,xs=v),algo='sha256')
}
