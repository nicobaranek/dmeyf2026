suppressPackageStartupMessages(library(data.table))
root<-Sys.getenv('TASK_ROOT')
choices<-c('/home/ds/epic_run/datasets/competencia_02.csv',
 '/home/ds/epic_avg_mayo_v1/datasets/competencia_02.csv',
 '/home/ds/epic_auc_junio_v1/datasets/competencia_02.csv',
 '/home/ds/epic_avg_mayo_v1/datasets/competencia_02_crudo.csv.gz',
 file.path(root,'competencia_02_crudo.csv.gz'))
choices<-choices[file.exists(choices)]
stopifnot(length(choices)>0)
path<-choices[1]
cols<-names(fread(path,nrows=0))
if('clase_ternaria' %in% cols) {writeLines(path,file.path(root,'dataset_path.txt'));quit(status=0)}
d<-fread(path)
stopifnot(all(c('numero_de_cliente','foto_mes','internet') %in% names(d)))
d<-d[foto_mes<=202108L]
stopifnot(max(d$foto_mes)==202108L,!anyDuplicated(d[,.(numero_de_cliente,foto_mes)]))
s<-d[,.(pos=.I,numero_de_cliente,p=as.integer(foto_mes%/%100L)*12L+foto_mes%%100L)]
setorder(s,numero_de_cliente,p)
s[,c('p1','p2'):=shift(p,1:2,type='lead'),by=numero_de_cliente]
last<-2021L*12L+8L
s[p<last-1L,lab:='CONTINUA']
s[p<last & (is.na(p1)|p+1L<p1),lab:='BAJA+1']
s[p<last-1L & p+1L==p1 & (is.na(p2)|p+2L<p2),lab:='BAJA+2']
setorder(s,pos);d[,clase_ternaria:=s$lab];d[foto_mes>202106L,clase_ternaria:=NA_character_]
out<-file.path(root,'competencia_02.csv');fwrite(d,paste0(out,'.tmp'));stopifnot(file.rename(paste0(out,'.tmp'),out));writeLines(out,file.path(root,'dataset_path.txt'))
