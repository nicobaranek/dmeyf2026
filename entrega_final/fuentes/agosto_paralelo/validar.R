source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
for(f in list.files(PKG,pattern='[.]R$',full.names=TRUE))invisible(parse(file=f))
stopifnot(!identical(seeds(128),seeds(128,230063L)),length(unique(seeds(128,230063L)))==128L)
stopifnot(identical(as.integer(seeds(3)),c(150497L,931363L,240707L)),length(unique(seeds(128)))==128L)
if(requireNamespace('primes',quietly=TRUE))stopifnot(identical(as.integer(primes::generate_primes(min=100000,max=1000000)),generate_primes(100000,1000000)))
original<-getwd();td<-tempfile('preflight_');dir.create(td);setwd(td)
# Labels depend on observed future presence, never on August labels supplied in a CSV.
z<-data.table(numero_de_cliente=c(1,1,1,2,2,3),foto_mes=c(202106,202107,202108,202106,202107,202106),clase_ternaria=c('CONTINUA',NA,NA,'BAJA+2',NA,'BAJA+1'))
b<-validate_aug_labels(copy(z));stopifnot(all(is.na(b[foto_mes>202106,clase_ternaria])))
z[1,clase_ternaria:='BAJA+1'];stopifnot(inherits(try(validate_aug_labels(z),silent=TRUE),'try-error'))
# Exact same sampled rows as the original full-table runif method.
set.seed(230047,kind="L'Ecuyer-CMRG");legacy<-which(runif(1000)<=.1 | seq_len(1000)%%7==0)
set.seed(230047,kind="L'Ecuyer-CMRG");idx<-seq_len(1000);new<-idx[runif(length(idx))<=.1 | idx%%7==0]
stopifnot(identical(legacy,new))
# Real feature code: client boundaries, lag12, zero DQ, future invariance, wide allocation.
x<-data.table(numero_de_cliente=rep(1:2,each=18),foto_mes=rep(c(202001:202012,202101:202106),2),v=as.double(1:36),internet=1,clase_ternaria='CONTINUA')
x[foto_mes==202002,v:=0]
a<-prepare_features(copy(x));stopifnot(a[numero_de_cliente==1 & foto_mes==202105,v_lag12]==5,!any(grepl('internet',names(a))))
# AVG numerical oracle: includes present, ignores NA, no cross-client leakage.
stopifnot(isTRUE(all.equal(avg_hist(c(NA,2,NA,4)),c(NA,2,2,3))))
xxavg<-copy(x);aa<-prepare_features(copy(xxavg),'avg')
for(id in unique(xxavg$numero_de_cliente)) {
 v<-xxavg[numero_de_cliente==id,v];v[xxavg[numero_de_cliente==id,foto_mes]==202002L]<-NA_real_
 expected<-vapply(seq_along(v),function(i)if(all(is.na(v[seq_len(i)])))NA_real_ else mean(v[seq_len(i)],na.rm=TRUE),numeric(1))
 stopifnot(isTRUE(all.equal(aa[numero_de_cliente==id,v_avg],expected)))
}
xxavg[foto_mes==202106L,v:=1e9];bb<-prepare_features(xxavg,'avg')
stopifnot(identical(aa[foto_mes<202106L,v_avg],bb[foto_mes<202106L,v_avg]))
wide<-copy(x);for(k in 1:151)set(wide,j=paste0('z',k),value=as.numeric(seq_len(nrow(wide))))
wideavg<-prepare_features(wide,'avg');stopifnot(sum(grepl('_avg$',names(wideavg)))==152L)
cat('AVG_ORACULO_OK: incluye T, NA, clientes, tabla ancha, sin futuro\n')
# Numerical oracle, NA handling, client reset, exclusion of present/future.
xx<-c(NA,2,4,8,NA,20,1,3,9);ii<-c(rep(1,6),rep(2,3))
z<-historical_ci(xx,ii)
for(i in seq_along(xx)) {
 prev<-which(seq_along(xx)<i & ii==ii[i]);h<-xx[prev];h<-h[is.finite(h)]
 expected<-c(if(length(h))mean(h) else NA_real_,NA_real_,NA_real_)
 if(length(h)>=2)expected[2:3]<-mean(h)+c(-1,1)*qt(.975,length(h)-1)*sd(h)/sqrt(length(h))
 stopifnot(isTRUE(all.equal(as.numeric(z[i,]),expected,tolerance=1e-12)))
}
xx[6]<-1e9;zz<-historical_ci(xx,ii);stopifnot(identical(z[1:6,],zz[1:6,]))
base<-prepare_features(copy(x),FALSE);aug<-prepare_features(copy(x),TRUE)
stopifnot(identical(as.list(base),as.list(aug[,names(base),with=FALSE])),ncol(aug)==ncol(base)+3L)
cat('CLASICA_ORACULO_OK: media, Student95, NA, clientes, exclusion actual/futuro y baseline intacto\n')
# IDs export has no header, no scores, no duplicated or foreign IDs, deterministic ties.
ids<-data.table(numero_de_cliente=c(30,10,20),foto_mes=202108L)
export_ids(ids,c(.5,.5,.1),2L,'ids.txt');stopifnot(identical(readLines('ids.txt'),c('10','30')))
stopifnot(inherits(try(export_ids(ids,c(NA,.5,.1),2L,'bad.txt'),silent=TRUE),'try-error'))
ids[1,foto_mes:=202107L];stopifnot(inherits(try(export_ids(ids,c(.5,.5,.1),2L,'bad.txt'),silent=TRUE),'try-error'))
# Native LightGBM: two seeds, repeated process, persisted binary, verified checkpoint.
Sys.setenv(WALK_IO=file.path(td,'bin'),WALK_CHILD=file.path(PKG,'child.R'))
RUN_CONTEXT<-'preflight';set.seed(42);x<-matrix(rnorm(210000L*4L),ncol=4);colnames(x)<-paste0('v',1:4);y<-as.integer(x[,1]+x[,2]>0)
dataset_train_final<-as.data.table(x);dataset_train_final[,`:=`(clase01=y,training=1L)];campos_buenos<-colnames(x)
p<-list(objective='binary',verbosity=-1,num_iterations=4L,num_leaves=7L,min_data_in_leaf=5L,feature_pre_filter=FALSE,force_row_wise=TRUE,deterministic=TRUE,max_bin=31L,num_threads=1L,seed=150497L)
golddata<-lgb.Dataset(x,label=y,free_raw_data=FALSE)
for(seed in c(150497L,931363L)) {
 p$seed<-seed;m<-load_or_train(NULL,p,'FINAL',paste0('models/',seed,'.txt'));gold<-lgb.train(data=golddata,params=p)
 stopifnot(max(abs(predict(m,x)-predict(gold,x)))<1e-12)
}
source(file.path(PKG,'recovery.R'));p$seed<-240707L
m<-load_or_train(NULL,p,'FINAL','models/240707.txt');gold<-lgb.train(data=golddata,params=p)
stopifnot(max(abs(predict(m,x)-predict(gold,x)))<1e-12)
mtime<-file.info('models/240707.txt')$mtime;m<-load_or_train(NULL,p,'FINAL','models/240707.txt');stopifnot(identical(mtime,file.info('models/240707.txt')$mtime))
# Verify the source-model reader, exact parameters, seeds and corruption rejection.
writeLines(paste0('lightgbm_',as.character(packageVersion('lightgbm'))),'sessionInfo.txt')
v<-verify_source(td,'models',3L);stopifnot(identical(v$features,colnames(x)))
cat('tampered',file='models/240707.txt',append=TRUE)
stopifnot(inherits(try(verify_source(td,'models',3L),silent=TRUE),'try-error'))
setwd(original);unlink(td,recursive=TRUE)
cat('VALIDACION_OK: semillas, etiquetas, muestreo, features originales, clasica95, no futuro, IDs, LightGBM aislado y reinicio\n')

# Regression: an existing prob column must NOT override function argument.
ids<-data.table(numero_de_cliente=1:16000,clase_ternaria=c(rep('BAJA+2',8000),rep('CONTINUA',8000)),prob=seq(1,0,length.out=16000))
a<-metric(ids,ids$prob,'control');b<-metric(ids,rev(ids$prob),'inverso')
stopifnot(abs(a$env11000-8497.5)<1e-8,abs(b$env11000-2997.5)<1e-8)
cat('REGRESION_PROB_OK: argumento prevalece sobre columna existente\n')
