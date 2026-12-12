# Codigo provisto por Nicky: promedio acumulado, incluye T, ignora NA.
avg_hist <- function(x) {
  x <- as.numeric(x)
  ok <- !is.na(x)
  num <- cumsum(fifelse(ok, x, 0))
  den <- cumsum(ok)
  fifelse(den > 0, num / den, NA_real_)
}
agregar_avg <- function(dataset, campos_orig) {
  stopifnot(!any(c('numero_de_cliente','foto_mes','clase_ternaria','internet') %in% campos_orig))
  stopifnot(!anyDuplicated(dataset[, .(numero_de_cliente, foto_mes)]))
  setorder(dataset, numero_de_cliente, foto_mes)
  dataset[, (paste0(campos_orig, '_avg')) := lapply(.SD, avg_hist),
          by=numero_de_cliente, .SDcols=campos_orig]
  invisible(dataset)
}
