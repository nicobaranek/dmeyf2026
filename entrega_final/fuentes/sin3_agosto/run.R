suppressPackageStartupMessages(library(data.table))
library(lightgbm); library(digest); library(jsonlite)
setDTthreads(6L); options(scipen=999); RNGkind("L'Ecuyer-CMRG")
ROOT <- Sys.getenv('TASK_ROOT'); PKG <- file.path(ROOT,'paquete')
stopifnot(nzchar(ROOT), as.character(packageVersion('lightgbm'))=='4.7.0.99')
source(file.path(PKG,'recovery.R'))
bitacora <- function(x) {cat(format(Sys.time(),tz='UTC'), x, '\n'); flush.console()}
params <- jsonlite::fromJSON(file.path(PKG,'params.json'))
stopifnot(params$num_iterations==32L, params$num_leaves==32L, isTRUE(params$deterministic))
expected <- readLines(file.path(PKG,'features.txt'))
raw <- Sys.getenv('DATASET_PATH')
stopifnot(file.exists(raw), digest(file=raw,algo='sha256')==readLines(file.path(PKG,'raw_sha.txt')))
setwd(file.path(ROOT,'resultados'))
RUN_CONTEXT <- digest(list(task='SIN3_AGOSTO_V1', params=params, data=readLines(file.path(PKG,'raw_sha.txt')), code=readLines(file.path(PKG,'SHA256SUMS')), version=as.character(packageVersion('lightgbm'))),algo='sha256')
stopifnot(!file.exists('context.rds')); atomic_rds(RUN_CONTEXT,'context.rds')
writeLines(capture.output(sessionInfo()),'sessionInfo.txt')
# Reconstruyo el target con presencia observada hasta agosto, sin usar etiquetas futuras.
bitacora('LEYENDO_DATASET_CRUDO')
dataset <- fread(raw, stringsAsFactors=TRUE)
stopifnot(!any(c('clase_ternaria','training','azar','clase01') %in% names(dataset)))
stopifnot(all(c('numero_de_cliente','foto_mes','internet','tmobile_app','cmobile_app_trx') %in% names(dataset)))
dataset <- dataset[foto_mes<=202108L]
stopifnot(max(dataset$foto_mes)==202108L, !anyDuplicated(dataset[,.(numero_de_cliente,foto_mes)]))
setorder(dataset,numero_de_cliente,foto_mes)
s <- dataset[,.(pos=.I,numero_de_cliente,p=as.integer(foto_mes%/%100L)*12L+foto_mes%%100L)]
s[,c('p1','p2'):=shift(p,1:2,type='lead'),by=numero_de_cliente]
last <- 2021L*12L+8L
s[p<last-1L,lab:='CONTINUA']
s[p<last & (is.na(p1)|p+1L<p1),lab:='BAJA+1']
s[p<last-1L & p+1L==p1 & (is.na(p2)|p+2L<p2),lab:='BAJA+2']
setorder(s,pos); dataset[,clase_ternaria:=s$lab]; rm(s); gc()
dataset[foto_mes>202106L,clase_ternaria:=NA_character_]
stopifnot(!anyNA(dataset[foto_mes<=202106L,clase_ternaria]))
months <- as.integer(format(seq(as.Date('2019-01-01'),as.Date('2021-06-01'),by='month'),'%Y%m'))
stopifnot(setequal(unique(dataset[foto_mes<=202106L,foto_mes]),months))
ids <- dataset[foto_mes==202108L,.(numero_de_cliente,foto_mes)]
stopifnot(nrow(ids)==164647L,!anyDuplicated(ids$numero_de_cliente),all(ids$numero_de_cliente==floor(ids$numero_de_cliente)),all(ids$numero_de_cliente>0))
writeLines(format(sort(ids$numero_de_cliente),scientific=FALSE,trim=TRUE),'universo_ids.txt')
stopifnot(digest(file='universo_ids.txt',algo='sha256')==readLines(file.path(PKG,'ids_sha.txt')))
PARAM <- list(etapa=list(dataquality=TRUE,FEhistlags=TRUE))
config <- list(tratamiento='sin3',training=list(campos_excluidos=c('numero_de_cliente','foto_mes','clase_ternaria')))
if( PARAM$etapa$dataquality ) {

  # campos_excluidos <- c("numero_de_cliente", "foto_mes", "clase_ternaria")
  campos_excluidos <- config$training$campos_excluidos
  campos_dq <- setdiff(colnames(dataset), campos_excluidos)
  campos_dq <- campos_dq[sapply(dataset[, ..campos_dq], is.numeric)]

  correcciones <- list()
  for (mes in sort(unique(dataset$foto_mes))) {
    filas <- which(dataset$foto_mes == mes)
    for (campo in campos_dq) {
      x <- dataset[[campo]][filas]
      if (!anyNA(x) && all(x == 0)) {
        set(dataset, i = filas, j = campo, value = NA)
        correcciones[[length(correcciones) + 1]] <- data.table(foto_mes = mes, variable = campo, filas = length(filas))
      }
    }
  }
  correcciones <- rbindlist(correcciones)
  cat("Variables pasadas a NA por mes:", nrow(correcciones), "\n")
  if (nrow(correcciones) > 0) {
    print(correcciones)
    fwrite(correcciones, "data_quality_correcciones.csv")
  }

  bitacora("Data Quality")
}


if (identical(config$tratamiento,'sin3')) {
 quitar <- c('internet','tmobile_app','cmobile_app_trx')
 stopifnot(all(quitar %in% names(dataset)))
 dataset[, (quitar) := NULL]
 writeLines(quitar,'variables_eliminadas.txt')
}
if( PARAM$etapa$FEhistlags ) {
  bitacora("Feature Engineering Historico lags START")   

  setorder(dataset, numero_de_cliente, foto_mes)

  campos_lag <- setdiff(colnames(dataset), campos_excluidos)
  campos_lag <- campos_lag[sapply(dataset[, ..campos_lag], is.numeric)]
  cat("Lags y deltas para", length(campos_lag), "variables\n")

  t0 <- Sys.time()
  dataset[, (paste0(campos_lag, "_lag1")) := shift(.SD, n = 1, fill = NA, type = "lag"), by = numero_de_cliente, .SDcols = campos_lag]
  dataset[, (paste0(campos_lag, "_lag2")) := shift(.SD, n = 2, fill = NA, type = "lag"), by = numero_de_cliente, .SDcols = campos_lag]
  dataset[, (paste0(campos_lag, "_lag12")) := shift(.SD, n = 12, fill = NA, type = "lag"), by = numero_de_cliente, .SDcols = campos_lag]

  for (campo in campos_lag) {
    dataset[, paste0(campo, "_delta1") := get(campo) - get(paste0(campo, "_lag1"))]
    dataset[, paste0(campo, "_delta2") := get(campo) - get(paste0(campo, "_lag2"))]
    dataset[, paste0(campo, "_delta12") := get(campo) - get(paste0(campo, "_lag12"))]
  }
  cat("Listo en", round(as.numeric(Sys.time() - t0, units = "secs"), 1), "seg |", ncol(dataset), "columnas\n")
  
  bitacora("Feature Engineering Historico lags END")
}
campos_buenos <- setdiff(names(dataset),'clase_ternaria')
if(!identical(campos_buenos,expected)) {
  print(list(faltan=setdiff(expected,campos_buenos),sobran=setdiff(campos_buenos,expected)))
  stop('SIN3: lista u orden de atributos diferente del original')
}
stopifnot(length(campos_buenos)==1045L,!any(grepl('^(internet|tmobile_app|cmobile_app_trx)($|_)',campos_buenos)))
atomic_table(data.table(feature=campos_buenos),'features.tsv')
# Mismo protocolo de agosto: undersampling fijo y target binario.
idx <- which(dataset$foto_mes<=202106L)
set.seed(230047L,kind="L'Ecuyer-CMRG")
keep <- runif(length(idx))<=.10 | dataset$clase_ternaria[idx] %in% c('BAJA+1','BAJA+2')
dataset_train_final <- copy(dataset[idx[keep]])
dataset_train_final[,`:=`(clase01=as.integer(clase_ternaria %in% c('BAJA+1','BAJA+2')),training=1L)]
stopifnot(all(dataset_train_final$foto_mes<=202106L),all(dataset_train_final$clase01 %in% 0:1))
X <- data.matrix(dataset[foto_mes==202108L,campos_buenos,with=FALSE])
stopifnot(identical(dataset[foto_mes==202108L,numero_de_cliente],ids$numero_de_cliente),identical(colnames(X),campos_buenos))
rm(dataset);gc()
# Misma secuencia de primos del protocolo de agosto, primeras 32 de 128.
generate_primes <- function(low,high) {ok<-rep(TRUE,high);ok[1L]<-FALSE;for(i in 2L:floor(sqrt(high)))if(ok[i])ok[seq.int(i*i,high,by=i)]<-FALSE;which(ok & seq_len(high)>=low)}
set.seed(230047L,kind="L'Ecuyer-CMRG")
sems <- sample(generate_primes(100000,1000000),128L)[1:32]
stopifnot(length(unique(sems))==32L)
writeLines(as.character(sems),'semillas.txt'); atomic_rds(params,'params.rds')
bitacora('SIN3_PREFLIGHT_OK: 1045 atributos, 164647 clientes, SIN_BO')
acc <- numeric(nrow(ids)); count <- 0L
for(sem in sems) {
  p <- params; p$seed <- sem
  f <- file.path('FINAL',paste0('modelo_',sem,'.txt'))
  model <- load_or_train(NULL,p,'FINAL',f)
  prob <- predict(model,X)
  stopifnot(length(prob)==nrow(ids),all(is.finite(prob)),all(prob>=0 & prob<=1))
  atomic_rds(prob,file.path('FINAL',paste0('pred_',sem,'.rds')))
  acc <- acc+prob; count <- count+1L
  rm(model,prob);gc();bitacora(paste('SEMILLA_COMPLETA',sem,'TOTAL',count))
  if(count%%8L==0L) {
    out <- copy(ids);out[,`:=`(prob=acc/count,n_modelos=count,componente='sin3')]
    atomic_table(out,file.path(ROOT,'salidas',paste0('sin3_predicciones_',count,'.tsv')))
    atomic_rds(list(component='sin3',n=count,semillas=sems[seq_len(count)],params=params,train_hasta=202106L,future=202108L,source='BO SIN3 rapido_v4 iter 8'),file.path(ROOT,'salidas',paste0('sin3_protocolo_',count,'.rds')))
  }
}
stopifnot(count==32L);writeLines('OK','COMPLETADO_32.txt');bitacora('SIN3_COMPLETADO_32')
