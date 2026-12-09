packages <- c(
  "shiny","bslib","dplyr","tidyr","readr","stringr","ggplot2","plotly",
  "leaflet","sf","httr2","jsonlite","DT","scales","digest","openssl"
)
missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly=TRUE)]
if(length(missing)) install.packages(missing, repos="https://cloud.r-project.org")
cat("Paket selesai diperiksa/diinstal.\n")
