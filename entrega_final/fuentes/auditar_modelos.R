library(data.table)
library(digest)
args <- commandArgs(TRUE)
raiz <- args[1]
salida <- args[2]
dir_original <- file.path(raiz, 'evidencia')

# Comparo los parámetros efectivamente usados, no los parámetros de ejemplo del YAML.
archivos <- list.files(file.path(dir_original, 'resultados'), pattern='[.]txt[.]rds$',
                       recursive=TRUE, full.names=TRUE)
stopifnot(length(archivos) > 0L)
filas <- lapply(archivos, function(f) {
  rel <- substring(f, nchar(dir_original)+2L)
  generado <- file.path(raiz, rel)
  stopifnot(file.exists(generado))
  original <- readRDS(f)
  nuevo <- readRDS(generado)
  stopifnot(identical(original$params, nuevo$params))
  modelo <- sub('[.]rds$', '', generado)
  stopifnot(identical(digest::digest(file=modelo, algo='sha256'), nuevo$sha))
  data.table(archivo=rel, semilla=nuevo$params$seed,
             learning_rate=nuevo$params$learning_rate,
             num_iterations=nuevo$params$num_iterations,
             num_leaves=nuevo$params$num_leaves,
             min_sum_hessian_in_leaf=nuevo$params$min_sum_hessian_in_leaf,
             sha_original=original$sha, sha_nuevo=nuevo$sha,
             modelo_identico=identical(original$sha, nuevo$sha))
})
tabla <- rbindlist(filas, fill=TRUE)
stopifnot(!anyDuplicated(tabla$archivo))
# La lista de atributos tiene que coincidir en las corridas donde se guardó el listado.
for (f in list.files(file.path(dir_original, 'resultados'), pattern='^features[.]tsv$',
                     recursive=TRUE, full.names=TRUE)) {
  rel <- substring(f, nchar(dir_original)+2L)
  nuevo <- file.path(raiz, rel)
  stopifnot(file.exists(nuevo), identical(fread(f)$feature, fread(nuevo)$feature))
}
fwrite(tabla, paste0(salida,'_modelos.tsv'), sep='\t')
cat('Parámetros y semillas coincidentes:', nrow(tabla), '\n')
cat('Modelos idénticos por SHA:', sum(tabla$modelo_identico), '\n')
