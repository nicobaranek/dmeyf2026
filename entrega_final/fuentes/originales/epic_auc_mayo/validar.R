library(data.table);library(digest);library(lightgbm);library(jsonlite)
for(f in c('run.R','recovery.R','child.R','comparar.R','protocol.R','validar_fuentes.R'))invisible(parse(file=f))
source('protocol.R');source('recovery.R')
validate_protocol(c(201901L,202101L),202103L,c(201901L,202103L),202105L)
stopifnot(inherits(try(validate_protocol(202102L,202103L,202103L,202105L),silent=TRUE),'try-error'))
# Exercise actual subprocess/binning/cache code before reading the large dataset.
original<-getwd();td<-tempfile('walktest');dir.create(td);setwd(td)
Sys.setenv(WALK_IO=file.path(td,'bin'),WALK_CHILD=file.path(original,'child.R'))
RUN_CONTEXT<-'test';set.seed(42);x<-matrix(rnorm(210000L*4L),ncol=4);colnames(x)<-paste0('v',1:4);y<-as.integer(x[,1]+x[,2]>0)
dataset_train<-as.data.table(x);dataset_train[,`:=`(clase01=y,training=1L)];dataset_train_final<-copy(dataset_train);campos_buenos<-colnames(x)
p<-list(objective='binary',verbosity=-1,num_iterations=4L,num_leaves=7L,min_data_in_leaf=5L,feature_pre_filter=FALSE,force_row_wise=TRUE,deterministic=TRUE,max_bin=31L,num_threads=1L,seed=150497L)
d<-lgb.Dataset(x,label=y,free_raw_data=FALSE)
for(seed in c(150497L,931363L)) {
 p$seed<-seed;m<-load_or_train(NULL,p,'BO');gold<-lgb.train(data=d,params=p)
 stopifnot(max(abs(predict(m,x)-predict(gold,x)))<1e-12)
}
# Source anew to emulate a process restart; binary lineage must remain identical.
source(file.path(original,'recovery.R'));p$seed<-240707L
m<-load_or_train(NULL,p,'BO');gold<-lgb.train(data=d,params=p)
stopifnot(max(abs(predict(m,x)-predict(gold,x)))<1e-12)
before<-length(list.files('cache_BO'));m<-load_or_train(NULL,p,'BO');stopifnot(before==length(list.files('cache_BO')))
p$seed<-150497L;m<-load_or_train(NULL,p,'FINAL','modelitos/m.txt');stopifnot(length(predict(m,x))==nrow(x))
# Metrics use exact fixed counts, stable ID tiebreak, and finite probabilities.
ids<-data.table(numero_de_cliente=1:16000,clase_ternaria=rep(c('BAJA+2','CONTINUA'),8000))
q<-seq(1,0,length.out=16000);r<-metric_walk(ids,q,'test')
stopifnot(abs(r$ganancia_11000 - 5500*(1.0725-.0275))<1e-7)
stopifnot(inherits(try(metric_walk(ids,rep(NA_real_,16000),'bad'),silent=TRUE),'try-error'))
setwd(original);unlink(td,recursive=TRUE);Sys.unsetenv(c('WALK_IO','WALK_CHILD'))
cat('VALIDACION_OK ventanas, procesos aislados, binning, reinicio, checkpoints, metrica\n')

stopifnot(auc_binary(c(0,1),c(0,1))==1,auc_binary(c(0,1),c(1,0))==0,
 auc_binary(c(0,1),c(.5,.5))==.5,auc_binary(c(1,0,1),c(1,.5,0))==.5)
set.seed(17);yy<-sample(0:1,100,TRUE);ss<-sample(1:10,100,TRUE)
brute<-mean(outer(ss[yy==1],ss[yy==0],'>')+.5*outer(ss[yy==1],ss[yy==0],'=='))
stopifnot(abs(auc_binary(yy,ss)-brute)<1e-14)
ids<-data.table(numero_de_cliente=1:16000,clase_ternaria=c(rep('BAJA+2',8000),rep('CONTINUA',8000)),prob=seq(1,0,length.out=16000))
stopifnot(metric_walk(ids,rev(ids$prob),'reverse')$ganancia_11000 < metric_walk(ids,ids$prob,'direct')$ganancia_11000)
cat('AUC_Y_PROBABILIDADES_OK: empates, pares, ranking y columna preexistente\n')
