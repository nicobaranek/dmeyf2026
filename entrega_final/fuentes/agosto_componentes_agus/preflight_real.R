source(file.path(Sys.getenv('TASK_ROOT'),'paquete/common.R'))
epic<-verify_source('/home/ds/epic_run/resultados/sin_internet_230047','modelitos',128L)
stopifnot(length(epic$features)==1059L)
aug<-'/home/ds/epic_agosto_dos_v1/resultados'
stopifnot(file.exists(file.path(aug,'COMPLETADO.txt')))
b<-fread(file.path(aug,'predicciones_agosto_dos.tsv'))
stopifnot(nrow(b)==164647L,all(b$foto_mes==202108L),!anyDuplicated(b$numero_de_cliente),all(is.finite(b$prob_230047)),all(is.finite(b$prob_230063)))
fixed<-readRDS('/home/ds/epic_fixed6000/resultados/fijo6000_230047/parametros_fijos.rds')
stopifnot(fixed$semilla==150497L,fixed$params$learning_rate==.01,fixed$params$num_leaves==2048L,fixed$params$min_sum_hessian_in_leaf==.0001)
ff<-fread('/home/ds/epic_fixed6000/resultados/fijo6000_230047/features.csv')$feature
stopifnot(identical(ff,epic$features))
intra<-verify_source('/home/ds/epic_intrames128_v1/resultados/202106','FINAL',128L)
stopifnot(length(intra$features)==1605L)
# Preserve complete source provenance for every component.
atomic_rds(list(epic=epic,fixed=fixed,intra=intra,baseline_sha=digest::digest(file=file.path(aug,'predicciones_agosto_dos.tsv'),algo='sha256')),file.path(ROOT,'fuentes.rds'))
cat('FUENTES_AGOSTO_OK: EPIC original, fijo3000 y intrames128 junio verificados; agosto protegido\n')
