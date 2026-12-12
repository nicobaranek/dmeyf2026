for(f in list.files('.',pattern='[.]R$',full.names=TRUE))invisible(parse(file=f));cat('R_PARSE_ALL_OK\n')
