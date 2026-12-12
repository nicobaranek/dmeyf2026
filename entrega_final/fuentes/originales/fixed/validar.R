library(data.table);library(digest);library(lightgbm);library(jsonlite)
invisible(parse(file='run.R'));source('recovery.R')
# Verify callbacks and continuation on a tiny synthetic dataset before large data.
set.seed(17);x <- matrix(rnorm(400),100,4);y <- as.integer(x[,1]>0)
d <- lgb.Dataset(x,label=y,free_raw_data=FALSE)
p <- list(objective='binary',num_leaves=3,min_data_in_leaf=2,num_threads=1,verbosity=-1,deterministic=TRUE,force_col_wise=TRUE)
seen <- integer();cb <- function(env){seen <<- c(seen,env$iteration);stopifnot(!is.null(env$model))}
m <- lgb.train(params=p,data=d,nrounds=3L,callbacks=list(cb))
stopifnot(identical(as.integer(seen),1:3))
f <- tempfile();lgb.save(m,filename=f)
m2 <- lgb.train(params=p,data=d,nrounds=2L,init_model=f)
stopifnot(m2$current_iter()==5L,length(predict(m2,x))==100L)
unlink(f)
cat('R_VALIDATION_OK callback, checkpoint y continuacion\n')
