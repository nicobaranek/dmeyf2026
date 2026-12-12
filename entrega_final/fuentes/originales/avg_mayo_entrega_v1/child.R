a<-commandArgs(TRUE);r<-readRDS(a[1]);.libPaths(r$libs)
suppressPackageStartupMessages(library(lightgbm));library(digest)
stopifnot(as.character(packageVersion('lightgbm'))==r$version)
if(r$mode=='raw') {z<-readRDS(r$data);d<-lgb.Dataset(z$matrix,label=z$label,free_raw_data=FALSE)} else d<-lgb.Dataset(r$data,free_raw_data=FALSE)
p<-r$params;n<-as.integer(p$num_iterations);p$num_iterations<-NULL
# Each model is isolated. Completed checkpoints are reused; no silent partial continuation.
cb<-function(env) {
 if(env$iteration %% 100L==0L) {
  jsonlite::write_json(list(phase=r$phase,semilla=p$seed,arboles=env$iteration,objetivo=n,utc=format(Sys.time(),tz='UTC')),paste0(r$output,'.avance.tmp'),auto_unbox=TRUE)
  file.rename(paste0(r$output,'.avance.tmp'),r$progress)
 }
}
m<-lgb.train(params=p,data=d,nrounds=n,callbacks=list(cb))
if(r$mode=='raw') {
 unlink(paste0(r$binary,'.tmp'));lgb.Dataset.save(d,paste0(r$binary,'.tmp'))
 stopifnot(file.rename(paste0(r$binary,'.tmp'),r$binary))
}
lgb.save(m,r$output)
