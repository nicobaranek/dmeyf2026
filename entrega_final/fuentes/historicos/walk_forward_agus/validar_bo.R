needed<-c('data.table','R.utils','rlist','rlang','ulimit','primes','bbotk','mlr3','mlr3mbo','mlr3learners','DiceKriging','lightgbm','yaml','paradox','Rcpp','digest','jsonlite')
missing<-needed[!vapply(needed,requireNamespace,logical(1),quietly=TRUE)]
if(length(missing))stop(paste('Faltan paquetes:',paste(missing,collapse=',')))
library(data.table);library(mlr3);library(mlr3learners);library(mlr3mbo);library(mlr3tuning);library(bbotk);library(paradox);library(DiceKriging);library(yaml);library(primes)
source('protocol.R')
cfg<-yaml::read_yaml('config-epic.yaml',eval.expr=TRUE)
validate_protocol(cfg$training$train,cfg$training$validate,cfg$produccion$train_final,cfg$produccion$future)
stopifnot(cfg$produccion$semillas_finales==128L,cfg$bayesian$ksemillerio==32L,cfg$bayesian$iteraciones_inteligentes==10L)
# Verify the fixed model's effective settings against the completed June experiment.
old_path<-'/home/ds/epic_fixed6000/resultados/fijo6000_230047/parametros_fijos.rds'
stopifnot(file.exists(old_path))
old<-readRDS(old_path)$params
expected<-cfg$lgbm$fijos
expected$num_iterations<-NULL;expected$learning_rate<-.01;expected$num_leaves<-2048L;expected$min_sum_hessian_in_leaf<-.0001
k<-setdiff(names(old),c('seed','num_iterations'))
stopifnot(setequal(k,names(expected)),isTRUE(all.equal(old[k],expected[k],check.attributes=FALSE)))
set.seed(230047,kind="L'Ecuyer-CMRG");stopifnot(identical(as.integer(sample(generate_primes(min=100000,max=1000000),128L)[1:3]),c(150497L,931363L,240707L)))
o<-ObjectiveRFun$new(fun=function(xs)list(metrica=-(xs$learning_rate-.4)^2-(xs$min_sum_hessian_in_leaf_log-1)^2),domain=do.call(paradox::ps,cfg$lgbm$hs),codomain=ps(metrica=p_dbl(tags='maximize')),id='preflight')
i<-OptimInstanceBatchSingleCrit$new(objective=o,terminator=trm('evals',n_evals=18L))
s<-srlrn(lrn('regr.km',optim.method='BFGS',nugget.estim=TRUE,control=list(trace=FALSE)))
a<-acqf('ei');ao<-acqo(optimizer=opt('random_search',batch_size=1000),terminator=trm('evals',n_evals=1000))
optimizer<-opt('mbo',loop_function=bayesopt_ego,surrogate=s,acq_function=a,acq_optimizer=ao)
optimizer$optimize(i)
stopifnot(nrow(i$archive$data)==18L)
f<-tempfile();saveRDS(as.data.table(i$archive$data),f);stopifnot(nrow(readRDS(f))==18L);unlink(f)
cat('VALIDACION_BO_OK 8 iniciales + 10 inteligentes; archivo RDS\n')
