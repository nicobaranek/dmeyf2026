source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
s<-verify_source('/home/ds/epic_run/resultados/sin_internet_230047','modelitos',128L);stopifnot(length(s$features)==1059L)
cat('FUENTE_EPIC128_VERIFICADA; CONTROL_PAREADO_32\n')
