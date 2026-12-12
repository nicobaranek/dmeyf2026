library(data.table);library(digest);library(lightgbm);library(jsonlite)
setDTthreads(2);source('fuente_mayo.R')
seeds<-function(n)seq_len(n)+100000L
PKG<-tempfile();dir.create(PKG);d<-file.path(PKG,'fuente_mayo');dir.create(d);dir.create(file.path(d,'modelitos'))
p<-list(objective='binary',num_iterations=3L,num_leaves=7L,learning_rate=.2,min_sum_hessian_in_leaf=.01,deterministic=TRUE,force_row_wise=TRUE,num_threads=1L,verbosity=-1,seed=100001L)
set.seed(1);X<-matrix(rnorm(800),200,4);colnames(X)<-paste0('v',1:4)
m<-lgb.train(params=p,data=lgb.Dataset(X,label=as.integer(X[,1]>0)))
f<-file.path(d,'modelitos/m_100001.txt');lgb.save(m,f)
for(sem in seeds(128L)) {
 q<-p;q$seed<-sem
 saveRDS(list(params=q,sha=digest(file=f,algo='sha256')),file.path(d,paste0('modelitos/m_',sem,'.txt.rds')))
}
writeLines(paste0('lightgbm_',as.character(packageVersion('lightgbm'))),file.path(d,'sessionInfo.txt'))
fwrite(data.table(learning_rate=rep(.2,18),min_sum_hessian_in_leaf=rep(.01,18),metrica=1:18),file.path(d,'BO_log.txt'),sep='\t')
cfg<-list(training=list(train=c(201901L,202101L),validate=202103L,semilla_primigenia=230047L,undersampling=.1),produccion=list(train_final=c(201901L,202103L),future=202105L,semillas_finales=128L,undersampling_final=.1),tratamiento='sin_internet',etapa=list(dataquality=TRUE,datadrifting=FALSE,FEintrames=FALSE,FEhistlags=TRUE,FEhisttends=FALSE),lgbm=list(fijos=list(deterministic=TRUE)))
s<-verify_mayo(cfg);stopifnot(identical(s$features,colnames(X)))
bad<-cfg;bad$training$validate<-202104L;stopifnot(inherits(try(verify_mayo(bad),silent=TRUE),'try-error'))
cat('CORRUPTO',file=f,append=TRUE);stopifnot(inherits(try(verify_mayo(cfg),silent=TRUE),'try-error'))
unlink(PKG,recursive=TRUE)
cat('FUENTE_TEST_OK 128 metadatos, parametros, ventanas, version y rechazo de corrupcion\n')
