source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
for(d in c('/home/ds/epic_walk_mayo_v1/resultados/walk_mayo_230047','/home/ds/epic_run/resultados/sin_internet_230047')) {
 s<-verify_source(d,'modelitos',128L);stopifnot(length(s$features)==1059L)
}
cat('FUENTES_128_VERIFICADAS_MAYO_JUNIO\n')
