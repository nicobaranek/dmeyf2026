source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
component<-Sys.getenv('COMPONENT');sd<-file.path(ROOT,'source',component)
manifest<-jsonlite::fromJSON(file.path(sd,'source.json'),simplifyVector=FALSE)
stopifnot(identical(manifest$component,component),manifest$n %in% c(32L,128L))
version<-paste(readLines(file.path(sd,'sessionInfo.txt'),warn=FALSE),collapse=' ')
stopifnot(paste0('lightgbm_',as.character(packageVersion('lightgbm'))) %in% strsplit(version,'[[:space:]]+')[[1]])
ms<-lapply(manifest$models,function(info) {
 f<-file.path(sd,info$meta)
 stopifnot(identical(digest::digest(file=f,algo='sha256'),info$meta_sha))
 m<-readRDS(f)
 stopifnot(identical(m$sha,info$model_sha),is.list(m$params))
 m
})
stopifnot(length(ms)==manifest$n)
params<-ms[[1]]$params;params$seed<-NULL
for(m in ms) {x<-m$params;x$seed<-NULL;stopifnot(identical(x,params))}
got<-vapply(ms,function(m)as.integer(m$params$seed),integer(1))
stopifnot(!anyDuplicated(got),setequal(got,seeds(manifest$n)),is.finite(params$learning_rate),params$num_iterations>0,isTRUE(params$deterministic))
if(component %in% c('control','intrames')) {
 other<-if(component=='control')'intrames' else 'control'
 od<-file.path(ROOT,'source',other)
 om<-jsonlite::fromJSON(file.path(od,'source.json'),simplifyVector=FALSE)$models[[1]]
 stopifnot(identical(digest::digest(file=file.path(od,om$meta),algo='sha256'),om$meta_sha))
 op<-readRDS(file.path(od,om$meta))$params;op$seed<-NULL
 stopifnot(identical(op,params))
 cat('PAREADO_HP_OK: control e intrames originales comparten parametros\n')
}
features<-readLines(file.path(sd,'features.txt'))
stopifnot(length(features)==switch(component,control=1059L,intrames=1605L,avg=1210L),!anyDuplicated(features),!any(grepl('^internet($|_)',features)))
atomic_rds(list(params=params,features=features,source=manifest),file.path(ROOT,'fuente.rds'))
cat('FUENTE_VERIFICADA ',component,' modelos_origen=',length(ms),' SIN_BO\n',sep='')
