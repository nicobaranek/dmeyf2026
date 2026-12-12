source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
basefile<-'/home/ds/epic_agosto_dos_v1/resultados/predicciones_agosto_dos.tsv'
src<-readRDS(file.path(ROOT,'fuentes.rds'));stopifnot(identical(src$baseline_sha,digest::digest(file=basefile,algo='sha256')))
x<-fread(basefile);setorder(x,numero_de_cliente)
stopifnot(nrow(x)==164647L,!anyDuplicated(x$numero_de_cliente),all(x$foto_mes==202108L))
for(comp in c('clasica','fijo','intrames'))for(n in c(3L,32L,128L)) {
 f<-file.path(ROOT,'resultados',comp,paste0('predicciones_',n,'.tsv'))
 if(!file.exists(f))next
 t<-fread(f);setorder(t,numero_de_cliente)
 stopifnot(identical(t$numero_de_cliente,x$numero_de_cliente),all(t$foto_mes==202108L),all(is.finite(t$prob)),all(t$prob>=0 & t$prob<=1))
 set(x,j=paste0(comp,n),value=t$prob)
}
recipes<-list(EPIC_DOS=x$prob_promedio)
if('fijo3' %in% names(x))recipes$EPIC230047_FIJO_50_50<-(x$prob_230047+x$fijo3)/2
if('intrames32' %in% names(x))recipes$EPIC230047_INTRAMES_50_50<-(x$prob_230047+x$intrames32)/2
cl<-if('clasica128' %in% names(x))'clasica128' else 'clasica32'
if(cl %in% names(x))recipes$EPIC_DOS_CLASICA_50_50<-(x$prob_promedio+x[[cl]])/2
if(all(c(cl,'fijo3','intrames32') %in% names(x)))recipes$TODOS_25_CADA_UNO_EXPLORATORIO<-(x$prob_promedio+x[[cl]]+x$fijo3+x$intrames32)/4
out<-file.path(ROOT,'salidas');dir.create(out,showWarnings=FALSE)
atomic_table(x,file.path(out,'predicciones_componentes_agosto.tsv'))
for(nm in names(recipes))for(k in c(10000L,11000L,12000L,13000L))export_ids(x,recipes[[nm]],k,file.path(out,paste0('CANDIDATO_',nm,'_',k,'.txt')))
writeLines(c('Candidatos no enviados. La mezcla con clasica y la mezcla de cuatro componentes no tienen validacion de ganancia conjunta.','Fijo: 3 semillas, 3000 arboles. Intrames:32, HP de fuente junio128. Clasica: se usa128 si completo, sino32.','EPIC_DOS contiene primigenias230047 y230063,128 cada una. CSV/TSV de predicciones por cliente, no usar como archivo de entrega.','No se infieren ganancias de agosto ni se selecciona automaticamente un corte.'),file.path(out,'LEEME.txt'))
cat('CANDIDATOS_AGOSTO_VERIFICADOS; NO_ENVIADOS\n')
