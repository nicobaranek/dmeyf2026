avg_hist<-function(x) {ok<-!is.na(x);den<-cumsum(ok);num<-cumsum(fifelse(ok,as.numeric(x),0));ans<-rep(NA_real_,length(x));ans[den>0]<-num[den>0]/den[den>0];ans}
prepare_features <- function(dataset,intrames=FALSE) {
 stopifnot('internet' %in% names(dataset))
 dataset[,internet:=NULL]
 setorder(dataset,numero_de_cliente,foto_mes)
 PARAM<-list(etapa=list(dataquality=TRUE,FEhistlags=TRUE))
 config<-list(training=list(campos_excluidos=c('numero_de_cliente','foto_mes','clase_ternaria')))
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


 if(identical(intrames,'intrames'))dataset<-calcular_fe_intrames(dataset)
 original_cols<-setdiff(names(dataset),campos_excluidos)
 original_cols<-original_cols[vapply(dataset[,..original_cols],is.numeric,logical(1))]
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
 if(isTRUE(intrames))dataset<-add_classic(dataset,original_cols)
 if(identical(intrames,'avg')) {
  for(field in original_cols) {
   values<-dataset[,.(value=avg_hist(get(field))),by=numero_de_cliente]$value
   stopifnot(length(values)==nrow(dataset))
   set(dataset,j=paste0(field,'_avg'),value=values)
  }
 }
 stopifnot(!any(grepl('^internet($|_)',names(dataset))))
 dataset
}
