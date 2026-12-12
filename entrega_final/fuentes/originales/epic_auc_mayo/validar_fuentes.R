library(data.table);library(digest);library(jsonlite);library(primes)
root<-'/home/ds/epic_intrames_mayo_v1';src<-file.path(root,'resultados/sin_internet')
stopifnot(read_json(file.path(root,'estado.json'))$exit_code==0,file.exists(file.path(src,'COMPLETADO.txt')))
p<-fread(file.path(src,'predicciones.tsv'))
stopifnot(nrow(p)>15000,!anyDuplicated(p$numero_de_cliente),all(p$foto_mes==202105L),all(is.finite(p$prob)),all(p$prob>=0 & p$prob<=1),all(p$clase_ternaria %in% c('BAJA+2','BAJA+1','CONTINUA')))
set.seed(230047,kind="L'Ecuyer-CMRG");seeds<-sample(generate_primes(100000,1000000),128L)[1:32]
for(sem in seeds) {
 f<-file.path(src,'FINAL',paste0('modelo_',sem,'.txt'));m<-readRDS(paste0(f,'.rds'))
 stopifnot(m$params$seed==sem,identical(m$sha,digest(file=f,algo='sha256')))
 features<-strsplit(sub('^feature_names=','',grep('^feature_names=',readLines(f),value=TRUE)),' ',fixed=TRUE)[[1]]
 stopifnot(length(features)==1059L,any(grepl('_lag12$',features)),any(grepl('_delta12$',features)),!any(grepl('^internet($|_)|^fe_b',features)))
}
cat('CONTROL_MAYO_OK 32 semillas; modelos y predicciones; lag12 presente; sin internet/intrames\n')
