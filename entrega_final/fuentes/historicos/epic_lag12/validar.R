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
# Actual group code on synthetic raw schema. Symbols that are raw variables are identified explicitly by naming convention.
raw_names<-unique(grep('^(m[a-z]|c[a-z]|t[a-z]|Visa_|Master_|cliente_|foto_mes$)',all.vars(body(calcular_fe_intrames)),value=TRUE))
raw_names<-setdiff(raw_names,c('cortes_edad','cortes_antig','cohorte_pares_tmp'))
d<-as.data.table(setNames(rep(list(rep(2,48)),length(raw_names)),raw_names))
d[,`:=`(numero_de_cliente=rep(1:3,each=16),foto_mes=rep(c(202001:202012,202101:202104),3),clase_ternaria='CONTINUA',internet=2)]
for(n in paste0('extra',1:10))d[,(n):=2.0]
u<-prepare_features(copy(d),TRUE)
stopifnot(all(FE_SELECCIONADAS %in% names(u)),all(paste0(FE_SELECCIONADAS,'_lag12') %in% names(u)))
d[foto_mes==202104,mpayroll:=1e9];v<-prepare_features(copy(d),TRUE)
stopifnot(identical(as.list(u[foto_mes<202104]),as.list(v[foto_mes<202104])))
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
cat('VALIDACION_OK: semillas, etiquetas, muestreo, features originales, intrames78, no futuro, IDs, LightGBM aislado y reinicio\n')

if(Sys.getenv('AUDIT_REAL')=='1') {
 for(month in c(202105L,202106L))verify_control(month)
 cat('FUENTES_REALES_OK: mayo y junio, 64 modelos con hashes, parametros y semillas verificados\n')
}

# Regression: an existing prob column must NOT override function argument.
ids<-data.table(numero_de_cliente=1:16000,clase_ternaria=c(rep('BAJA+2',8000),rep('CONTINUA',8000)),prob=seq(1,0,length.out=16000))
a<-metric(ids,ids$prob,'control');b<-metric(ids,rev(ids$prob),'inverso')
stopifnot(abs(a$env11000-8497.5)<1e-8,abs(b$env11000-2997.5)<1e-8)
cat('REGRESION_PROB_OK: argumento prevalece sobre columna existente\n')

# Ablation removes only lag12/delta12, preserves row order, labels and other columns.
f<-c('v','v_lag1','v_lag2','v_lag12','v_delta1','v_delta2','v_delta12')
t<-as.data.table(setNames(lapply(seq_along(f),function(i)as.double(1:30+i)),f));t[,clase01:=rep(0:1,15)];t[,training:=1L]
original<-copy(t);X<-data.matrix(t[,f,with=FALSE]);a<-list(train=t,X=X,features=f,ids=data.table(numero_de_cliente=1:30))
b<-remove_lag12(a);keep<-setdiff(f,c('v_lag12','v_delta12'))
stopifnot(identical(b$features,keep),identical(b$X,X[,keep]),identical(as.list(b$train),as.list(original[,setdiff(names(original),c('v_lag12','v_delta12')),with=FALSE])),identical(b$ids,a$ids))
stopifnot(inherits(try(remove_lag12(b),silent=TRUE),'try-error'))
cat('ABLACION_OK: solo lag12/delta12; filas, targets, lags1/2 y deltas1/2 intactos\n')
