verify_mayo <- function(cfg=NULL) {
 path<-file.path(PKG,'fuente_mayo')
 if(is.null(cfg))cfg<-yaml::read_yaml(file.path(path,'config-epic.yaml'),eval.expr=TRUE)
 stopifnot(identical(as.integer(cfg$training$validate),202103L),max(unlist(cfg$training$train))==202101L,
 max(unlist(cfg$produccion$train_final))==202103L,identical(as.integer(cfg$produccion$future),202105L),
 cfg$training$semilla_primigenia==230047,cfg$produccion$semillas_finales==128,
 cfg$training$undersampling==.1,cfg$produccion$undersampling_final==.1,
 cfg$tratamiento=='sin_internet',cfg$etapa$dataquality,!cfg$etapa$datadrifting,!cfg$etapa$FEintrames,
 cfg$etapa$FEhistlags,!cfg$etapa$FEhisttends,cfg$lgbm$fijos$deterministic)
 text<-paste(readLines(file.path(path,'sessionInfo.txt')),collapse=' ')
 stopifnot(paste0('lightgbm_',as.character(packageVersion('lightgbm'))) %in% strsplit(text,'[[:space:]]+')[[1]])
 fs<-list.files(file.path(path,'modelitos'),pattern='[.]txt[.]rds$',full.names=TRUE)
 stopifnot(length(fs)==128L)
 ms<-lapply(fs,readRDS);base<-ms[[1]]$params;exclude<-'seed'
 for(m in ms)stopifnot(identical(m$params[setdiff(names(m$params),exclude)],base[setdiff(names(base),exclude)]))
 actual<-as.integer(vapply(ms,function(m)m$params$seed,numeric(1)))
 stopifnot(setequal(actual,seeds(128L)),!anyDuplicated(actual),isTRUE(base$deterministic))
 model<-list.files(file.path(path,'modelitos'),pattern='[.]txt$',full.names=TRUE)
 stopifnot(length(model)==1L)
 meta<-readRDS(paste0(model,'.rds'));stopifnot(identical(meta$sha,digest::digest(file=model,algo='sha256')))
 header<-readLines(model,n=40L);line<-grep('^feature_names=',header,value=TRUE);stopifnot(length(line)==1L)
 features<-strsplit(sub('^feature_names=','',line),' ',fixed=TRUE)[[1]]
 stopifnot(!any(grepl('^internet($|_)',features)),!any(grepl('^fe_b',features)))
 log<-fread(file.path(path,'BO_log.txt'));stopifnot(nrow(log)==18L)
 stopifnot(all(c('learning_rate','min_sum_hessian_in_leaf','metrica') %in% names(log)))
 best<-log[which.max(metrica)]
 stopifnot(isTRUE(all.equal(as.numeric(base$learning_rate),best$learning_rate,tolerance=1e-10)),
 isTRUE(all.equal(as.numeric(base$min_sum_hessian_in_leaf),best$min_sum_hessian_in_leaf,tolerance=1e-10)))
 cat('FUENTE_MAYO_OK: BO enero/marzo, 18 evaluaciones, 128 metadatos y modelo fuente verificado\n')
 list(params=base,features=features,source='EPIC_sin_internet_mayo',source_model_sha=meta$sha)
}
