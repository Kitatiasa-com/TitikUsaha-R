# Jalankan dari root proyek: source("tests/validate_ui.R")
suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(dplyr)
  library(readr)
  library(stringr)
})

source("R/data_sources.R")
source("R/analysis_helpers.R")

districts <- district_options(NULL)
stopifnot(length(districts) == 30L)
stopifnot(any(normalize_name(districts) == "babakanciparay"))

analysis_markup <- htmltools::renderTags(analysis_ui("Status tes", NULL, list()))$html
stopifnot(grepl('id="business_type"', analysis_markup, fixed = TRUE))
stopifnot(grepl('id="business_category"', analysis_markup, fixed = TRUE))
stopifnot(grepl('id="district"', analysis_markup, fixed = TRUE))

search_markup <- htmltools::renderTags(searchable_district_input(
  "district_test", "Kecamatan", districts, placeholder = "Cari kecamatan..."
))$html
stopifnot(grepl('id="district_test"', search_markup, fixed = TRUE))
stopifnot(grepl('Pilih kecamatan', search_markup, fixed = TRUE))
stopifnot(grepl('placeholder', search_markup, fixed = TRUE))

comparison_markup <- htmltools::renderTags(comparison_ui(
  "Status tes", NULL, c("loc1", "loc2"),
  values = list(type = "", category = "Kuliner", locations = list(loc1 = NULL, loc2 = NULL))
))$html
stopifnot(grepl('id="comparison_type"', comparison_markup, fixed = TRUE))
stopifnot(grepl('id="comparison_category"', comparison_markup, fixed = TRUE))
stopifnot(grepl('id="comparison_inputs"', comparison_markup, fixed = TRUE))

message("VALIDASI UI LULUS: 30 kecamatan lokal tersedia; kontrol input analisis dan perbandingan terbentuk.")
