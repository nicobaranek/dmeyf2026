library(data.table)
feature_test<-function(dataset){
 dataset<-copy(dataset)[foto_mes<=202105L];dataset[,internet:=NULL]
 setorder(dataset,numero_de_cliente,foto_mes)
 PARAM<-list(etapa=list(dataquality=TRUE,FEhistlags=TRUE))
 config<-list(training=list(campos_excluidos=c('numero_de_cliente','foto_mes','clase_ternaria')))
 bitacora<-function(...)invisible(NULL)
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


 dataset
}
x<-data.table(numero_de_cliente=rep(1:2,each=18),foto_mes=rep(c(202001:202012,202101:202106),2),v=as.double(1:36),internet=1,clase_ternaria='CONTINUA')
x[foto_mes==202002,v:=0];x[foto_mes==202003 & numero_de_cliente==1,v:=NA_real_]
a<-feature_test(x);x[foto_mes==202106,v:=1e9];b<-feature_test(x)
stopifnot(identical(as.list(a),as.list(b)),!any(grepl('internet',names(a))))
stopifnot(all(is.na(a[foto_mes==202002,v])))
stopifnot(a[numero_de_cliente==1 & foto_mes==202105,v_lag12]==5)
stopifnot(a[numero_de_cliente==2 & foto_mes==202101,v_lag12]==19)
stopifnot(a[numero_de_cliente==1 & foto_mes==202105,v_delta1]==1)
cat('VALIDACION_FEATURES_OK sin futuro, por cliente, lags 1/2/12, delta y ceros
')
