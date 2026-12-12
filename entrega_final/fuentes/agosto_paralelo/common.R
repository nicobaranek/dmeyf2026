suppressPackageStartupMessages(library(data.table))
library(lightgbm);library(digest);library(jsonlite);
setDTthreads(6L)
options(scipen=999);RNGkind("L'Ecuyer-CMRG")
ROOT<-Sys.getenv('TASK_ROOT');stopifnot(nzchar(ROOT));PKG<-file.path(ROOT,'paquete')
source(file.path(PKG,'recovery.R'));source(file.path(PKG,'clasica.R'));source(file.path(PKG,'intrames.R'));source(file.path(PKG,'features.R'))
bitacora<-function(x) {cat(format(Sys.time(),tz='UTC'),x,'\n');flush.console()}
generate_primes<-function(low,high) {
 ok<-rep(TRUE,high);ok[1L]<-FALSE
 for(i in 2L:floor(sqrt(high)))if(ok[i])ok[seq.int(i*i,high,by=i)]<-FALSE
 which(ok & seq_len(high)>=low)
}
seeds<-function(n,primigenia=230047L) {set.seed(primigenia,kind="L'Ecuyer-CMRG");sample(generate_primes(100000,1000000),128L)[seq_len(n)]}
verify_source<-function(dir,subdir,n) {
 version_text<-paste(readLines(file.path(dir,'sessionInfo.txt'),warn=FALSE),collapse=' ')
 stopifnot(paste0('lightgbm_',as.character(packageVersion('lightgbm'))) %in% strsplit(version_text,'[[:space:]]+')[[1]])
 fs<-sort(list.files(file.path(dir,subdir),pattern='[.]txt[.]rds$',full.names=TRUE))
 stopifnot(length(fs)==n)
 ms<-lapply(fs,function(f) {m<-readRDS(f);model<-sub('[.]rds$','',f)
  stopifnot(identical(m$sha,digest::digest(file=model,algo='sha256')),is.list(m$params),is.finite(m$params$learning_rate),m$params$num_iterations>0)
  m})
 base<-ms[[1]]$params;base$seed<-NULL
 for(m in ms) {p<-m$params;p$seed<-NULL;stopifnot(identical(p,base))}
 got<-vapply(ms,function(m)as.integer(m$params$seed),integer(1))
 stopifnot(setequal(got,seeds(n)),!anyDuplicated(got),isTRUE(base$deterministic))
 model<-sub('[.]rds$','',fs[1]);header<-readLines(model,n=40L,warn=FALSE)
 feature_line<-grep('^feature_names=',header,value=TRUE);stopifnot(length(feature_line)==1L)
 list(params=base,features=strsplit(sub('^feature_names=','',feature_line),' ',fixed=TRUE)[[1]],
  hashes=setNames(vapply(ms,function(x)x$sha,character(1)),basename(fs)))
}
validate_aug_labels<-function(dataset) {
 # Only observed customer presence through August. Do not infer an August target.
 d<-dataset[,.(pos=.I,numero_de_cliente,p=as.integer(foto_mes%/%100L)*12L+foto_mes%%100L)]
 setorder(d,numero_de_cliente,p)
 d[,c('p1','p2'):=shift(p,1:2,type='lead'),by=numero_de_cliente]
 last<-2021L*12L+8L
 d[p<last-1L,lab:='CONTINUA']
 d[p<last & (is.na(p1)|p+1L<p1),lab:='BAJA+1']
 d[p<last-1L & p+1L==p1 & (is.na(p2)|p+2L<p2),lab:='BAJA+2']
 setorder(d,pos)
 train<-which(dataset$foto_mes<=202106L)
 stopifnot(!anyNA(d$lab[train]),identical(as.character(dataset$clase_ternaria[train]),d$lab[train]))
 dataset[foto_mes>202106L,clase_ternaria:=NA]
 dataset
}
prepare_data<-function(future,last_train,intrames=FALSE,primigenia=230047L) {
 raw<-Sys.getenv('DATASET_PATH');stopifnot(nzchar(raw))
 stopifnot(file.exists(raw))
 d<-fread(raw,stringsAsFactors=TRUE)
 stopifnot(all(c('numero_de_cliente','foto_mes','clase_ternaria','internet') %in% names(d)))
 stopifnot(!any(c('clase01','gan','azar','training') %in% names(d)))
 d<-d[foto_mes<=future]
 stopifnot(!anyDuplicated(d[,.(numero_de_cliente,foto_mes)]),all(c(last_train,future) %in% d$foto_mes))
 stopifnot(!anyNA(d$numero_de_cliente),all(d$numero_de_cliente>0),all(d$numero_de_cliente==floor(d$numero_de_cliente)))
 if(future==202108L)d<-validate_aug_labels(d)
 expected<-as.integer(format(seq(as.Date('2019-01-01'),as.Date(paste0(substr(last_train,1,4),'-',substr(last_train,5,6),'-01')),by='month'),'%Y%m'))
 stopifnot(setequal(unique(d[foto_mes<=last_train,foto_mes]),expected),!anyNA(d[foto_mes<=last_train,clase_ternaria]))
 universe<-sort(d[foto_mes==future,numero_de_cliente])
 d<-prepare_features(d,intrames)
 features<-setdiff(names(d),'clase_ternaria')
 stopifnot(!any(grepl('^internet($|_)',features)),!anyDuplicated(features))
 idx<-which(d$foto_mes<=last_train)
 set.seed(primigenia,kind="L'Ecuyer-CMRG")
 keep<-runif(length(idx))<=.1 | d$clase_ternaria[idx] %in% c('BAJA+1','BAJA+2')
 train<-copy(d[idx[keep]])
 train[,`:=`(clase01=as.integer(clase_ternaria %in% c('BAJA+1','BAJA+2')),training=1L)]
 ids<-copy(d[foto_mes==future,.(numero_de_cliente,foto_mes,clase_ternaria)])
 X<-data.matrix(d[foto_mes==future,features,with=FALSE])
 stopifnot(identical(sort(ids$numero_de_cliente),universe),all(ids$foto_mes==future),!anyDuplicated(ids$numero_de_cliente))
 rm(d);gc()
 list(train=train,ids=ids,X=X,features=features,universe=universe)
}
train_component<-function(params,phase,n,X,primigenia=230047L) {
 acc<-numeric(nrow(X))
 for(sem in seeds(n,primigenia)) {
  p<-params;p$seed<-sem
  model<-load_or_train(NULL,p,phase,file.path(phase,paste0('modelo_',sem,'.txt')))
  prob<-predict(model,X)
  stopifnot(length(prob)==nrow(X),all(is.finite(prob)),all(prob>=0 & prob<=1))
  atomic_rds(prob,file.path(phase,paste0('pred_',sem,'.rds')))
  acc<-acc+prob;rm(model,prob);gc()
  bitacora(paste(phase,'SEMILLA_COMPLETA',sem))
 }
 acc/n
}
metric<-function(ids,prob,name) {
 stopifnot(!anyNA(ids$clase_ternaria),all(is.finite(prob)),length(prob)==nrow(ids))
 t<-copy(ids);set(t,j="prob",value=prob);setorder(t,-prob,numero_de_cliente)
 t[,gain:=cumsum(ifelse(clase_ternaria=='BAJA+2',1.0725,-.0275))]
 sm<-frollmean(t$gain,1001L,align='center')
 r<-data.table(variante=name,max_exploratorio=max(sm,na.rm=TRUE),envios_exploratorio=which.max(sm))
 for(k in seq(8000L,15000L,500L))r[,(paste0('env',k)):=t$gain[k]]
 r
}
export_ids<-function(ids,prob,k,file) {
 stopifnot(nrow(ids)==length(prob),all(ids$foto_mes==202108L),!anyDuplicated(ids$numero_de_cliente),all(is.finite(prob)),all(prob>=0 & prob<=1),k>0,k<=nrow(ids))
 t<-copy(ids[,.(numero_de_cliente)]);set(t,j="prob",value=prob);setorder(t,-prob,numero_de_cliente)
 wanted<-format(t$numero_de_cliente[seq_len(k)],scientific=FALSE,trim=TRUE)
 stopifnot(all(grepl('^[0-9]+$',wanted)),!anyDuplicated(wanted))
 writeLines(wanted,paste0(file,'.tmp'));actual<-readLines(paste0(file,'.tmp'))
 stopifnot(identical(actual,wanted),length(actual)==k)
 stopifnot(file.rename(paste0(file,'.tmp'),file))
}


