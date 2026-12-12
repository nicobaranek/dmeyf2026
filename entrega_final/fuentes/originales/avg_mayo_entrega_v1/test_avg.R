library(data.table);setDTthreads(6);source('features_avg.R')
t<-data.table(numero_de_cliente=c(2,1,1,2,1),foto_mes=c(3,3,1,1,2),x=c(8,4,NA,0,2))
t<-agregar_avg(t,'x')
stopifnot(isTRUE(all.equal(t$x_avg,c(NA,2,3,0,4))))
# Wide table allocation, original columns, zero and all missing values.
nms<-paste0('x',1:1200)
w<-as.data.table(setNames(rep(list(c(NA_real_,0,6)),1200),nms))
w[,`:=`(numero_de_cliente=1L,foto_mes=1:3)]
w<-agregar_avg(w,nms)
stopifnot(ncol(w)==2402L,all(vapply(nms,function(n)identical(w[[paste0(n,'_avg')]],c(NA_real_,0,3)),logical(1))))
# Later rows cannot change historical values.
u<-data.table(numero_de_cliente=c(1,1,1),foto_mes=1:3,x=c(2,4,1e6))
v<-agregar_avg(copy(u[foto_mes<=2]),'x');u<-agregar_avg(u,'x')
stopifnot(identical(v$x_avg,u[foto_mes<=2,x_avg]))
stopifnot(all(is.na(avg_hist(c(NA,NA)))))
# Early sampling is identical to original full-table sampling for both windows.
d<-data.table(foto_mes=rep(202001:202006,each=100),clase_ternaria=rep(c('CONTINUA','BAJA+1','BAJA+2'),200),rowid=1:600)
for(months in list(202001:202003,202001:202005)) {
 old<-copy(d[foto_mes %in% months]);set.seed(230047,kind="L'Ecuyer-CMRG");old[,azar:=runif(.N)]
 gold<-old[azar<=.1 | clase_ternaria %in% c('BAJA+1','BAJA+2'),rowid]
 idx<-which(d$foto_mes %in% months);set.seed(230047,kind="L'Ecuyer-CMRG")
 keep<-runif(length(idx))<=.1 | d$clase_ternaria[idx] %in% c('BAJA+1','BAJA+2')
 stopifnot(identical(gold,d$rowid[idx[keep]]))
}
cat('AVG_TEST_OK NA, cero, clientes, orden, 1200 columnas, no futuro, muestreo equivalente\n')
