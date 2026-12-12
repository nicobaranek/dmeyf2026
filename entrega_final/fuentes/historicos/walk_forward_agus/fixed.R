source('/home/ds/epic_walk_mayo_v1/paquete/protocol.R')
ids<-copy(dfuture[,.(numero_de_cliente,foto_mes,clase_ternaria)])
stopifnot(all(ids$foto_mes==202105L),!anyDuplicated(ids$numero_de_cliente))
epic_prob<-tb_prediccion[[paste0('prob_final_',tb_bayesiana[1,iter])]]
stopifnot(length(epic_prob)==nrow(ids),all(is.finite(epic_prob)))
set.seed(230047,kind="L'Ecuyer-CMRG");fixed_seeds<-sample(generate_primes(min=100000,max=1000000),128L)[1:3]
stopifnot(identical(as.integer(fixed_seeds),c(150497L,931363L,240707L)))
probs<-list()
for(sem in fixed_seeds) {
 p<-PARAM$lgbm$param_fijos;p$num_iterations<-3000L;p$num_leaves<-2048L;p$learning_rate<-.01;p$min_sum_hessian_in_leaf<-.0001;p$seed<-sem
 model<-load_or_train(NULL,p,'FIXED',file.path('fixed',paste0('modelo_',sem,'.txt')))
 pr<-predict(model,X_future,num_iteration=3000L)
 stopifnot(all(is.finite(pr)),length(pr)==nrow(ids));probs[[as.character(sem)]]<-pr
 atomic_rds(pr,file.path('fixed',paste0('pred_',sem,'.rds')))
 rm(model);gc()
}
fixed_prob<-Reduce('+',probs)/3
ensemble_prob<-.5*epic_prob+.5*fixed_prob
pred<-copy(ids);pred[,`:=`(prob_epic=epic_prob,prob_fijo=fixed_prob,prob_ensemble=ensemble_prob)]
atomic_table(pred,'predicciones_mayo.tsv')
res<-rbindlist(list(metric_walk(ids,epic_prob,'EPIC_sin_internet_128'),metric_walk(ids,fixed_prob,'fijo3000_3'),metric_walk(ids,ensemble_prob,'ensemble_50_50')))
atomic_table(res,'comparacion_mayo.tsv');print(res)
writeLines('Metrica principal: ganancia a 11000 envios. Maximos son exploratorios. Candidatos elegidos previamente usando junio.','protocolo_evaluacion.txt')
writeLines(format(Sys.time(),tz='UTC'),'COMPLETADO.txt.tmp');stopifnot(file.rename('COMPLETADO.txt.tmp','COMPLETADO.txt'))
