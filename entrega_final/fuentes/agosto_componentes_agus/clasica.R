# Variante propia: IC Student 95% de media historica previa; no replica exacta del grupo.
Rcpp::cppFunction('Rcpp::NumericMatrix historical_ci(Rcpp::NumericVector x, Rcpp::NumericVector id) {
 int n=x.size(); Rcpp::NumericMatrix out(n,3); double mean=0, m2=0; int count=0;
 for(int i=0;i<n;i++) {
  if(i==0 || id[i]!=id[i-1]) {mean=0;m2=0;count=0;}
  out(i,0)=count ? mean : NA_REAL; out(i,1)=NA_REAL;out(i,2)=NA_REAL;
  if(count>=2) {double se=std::sqrt(std::max(0.0,m2)/(count-1)/count);double h=R::qt(.975,count-1,1,0)*se;out(i,1)=mean-h;out(i,2)=mean+h;}
  if(R_finite(x[i])) {count++;double delta=x[i]-mean;mean+=delta/count;m2+=delta*(x[i]-mean);}
 }
 return out;
}')
add_classic<-function(d,cols) {
 for(n in cols) {
  z<-historical_ci(as.numeric(d[[n]]),as.numeric(d$numero_de_cliente))
  for(j in 1:3)set(d,j=paste0(n,c('_clas_media','_clas_li95','_clas_ls95')[j]),value=z[,j])
 }
 d
}
