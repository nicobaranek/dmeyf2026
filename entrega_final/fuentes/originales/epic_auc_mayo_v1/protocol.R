month_index <- function(x) (x %/% 100L)*12L+x%%100L
validate_protocol <- function(train,validate,final,future) {
 stopifnot(identical(as.integer(validate),202103L),identical(as.integer(future),202105L),
 max(train)==202101L,max(final)==202103L,
 max(month_index(train))+2L<=month_index(validate),
 max(month_index(final))+2L<=month_index(future),
 !any(future %in% c(train,validate,final)))
 invisible(TRUE)
}
metric_walk <- function(ids,prob,variant) {
 stopifnot(nrow(ids)==length(prob),all(is.finite(prob)),all(prob>=0 & prob<=1),!anyNA(ids$clase_ternaria))
 t<-data.table::copy(ids);data.table::set(t,j="prob",value=prob);data.table::setorder(t,-prob,numero_de_cliente)
 t[,gain:=cumsum(ifelse(clase_ternaria=='BAJA+2',1.0725,-.0275))]
 sm<-data.table::frollmean(t$gain,1001L,align='center')
 r<-data.table::data.table(variante=variant,ganancia_max_exploratoria=max(sm,na.rm=TRUE),envios_max_exploratorio=which.max(sm),ganancia_11000=t$gain[11000L])
 for(k in seq(8000L,15000L,500L)) r[,(paste0('env',k)):=t$gain[k]]
 r
}

auc_binary <- function(label, score) {
 stopifnot(length(label)==length(score),length(label)>1L,all(is.finite(score)),!anyNA(label),all(label %in% c(0,1)))
 n1<-sum(label==1);n0<-sum(label==0);stopifnot(n1>0,n0>0)
 (sum(rank(score,ties.method='average')[label==1])-n1*(n1+1)/2)/(n1*n0)
}
