# Sumber data dan pengambilan geospasial
# Data OSM adalah data teridentifikasi, bukan sensus seluruh usaha.

read_population <- function() {
  x <- readr::read_csv("data/raw/penduduk_kecamatan_2025.csv", show_col_types = FALSE)
  required <- c("kecamatan", "jumlah_penduduk", "tahun_data", "semester_data")
  if (!all(required %in% names(x))) stop("Kolom dataset penduduk tidak lengkap. Periksa data/raw/penduduk_kecamatan_2025.csv")
  x %>% mutate(name_key = normalize_name(kecamatan))
}

read_umkm_total <- function() {
  x <- readr::read_csv("data/raw/umkm_total_kota_bandung_2022_2025.csv", show_col_types = FALSE)
  if (!all(c("tahun", "jumlah_umkm") %in% names(x))) stop("Struktur dataset total UMKM tidak sesuai.")
  x
}

read_umkm_category <- function(include_partial = FALSE) {
  x <- readr::read_csv("data/raw/umkm_jenis_usaha_2022_2023.csv", show_col_types = FALSE)
  # 2023 pada paket sumber hanya memuat empat kategori dan totalnya tidak sama
  # dengan total resmi kota. Default hanya mengembalikan tahun 2022 yang lengkap.
  if (!include_partial) x <- x %>% filter(tahun == 2022)
  x
}

# Batas kecamatan: BIG (utama) -> cache 30 hari -> file cadangan lokal.
# Urutan ini membuat analisis tetap jalan walau layanan BIG sedang mati.
get_bandung_boundaries <- function() {
  cache_dir <- "data/cache"
  cache_file <- file.path(cache_dir, "bandung_district_boundaries.rds")
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)

  big_error <- NULL
  x <- tryCatch(fetch_big_boundaries(), error = function(e) {
    big_error <<- conditionMessage(e)
    NULL
  })
  if (!is.null(x)) {
    try(saveRDS(x, cache_file), silent = TRUE)
    attr(x, "boundary_source") <- "BIG"
    return(x)
  }

  if (file.exists(cache_file)) {
    age_days <- as.numeric(difftime(Sys.time(), file.info(cache_file)$mtime, units = "days"))
    cached <- if (is.finite(age_days) && age_days <= 30) tryCatch(readRDS(cache_file), error = function(e) NULL) else NULL
    if (!is.null(cached) && inherits(cached, "sf") && nrow(cached) > 0 && "name" %in% names(cached)) {
      attr(cached, "boundary_source") <- "cache"
      return(cached)
    }
  }

  local_error <- NULL
  local <- tryCatch(read_local_boundaries(), error = function(e) {
    local_error <<- conditionMessage(e)
    NULL
  })
  if (!is.null(local)) {
    attr(local, "boundary_source") <- "lokal"
    attr(local, "boundary_note") <- big_error
    return(local)
  }

  stop(paste0("Batas dari BIG gagal (", big_error, ") dan file cadangan tidak bisa dibaca (", local_error, ")."))
}

fetch_big_boundaries <- function() {
  endpoint <- paste0(
    "https://geoservices.big.go.id/rbi/rest/services/BATASWILAYAH/",
    "BATAS_KECAMATAN_AR/MapServer/0/query"
  )
  where_options <- c("WADMKK='KOTA BANDUNG'", "WADMKK LIKE '%BANDUNG%'")
  last_error <- NULL
  x <- NULL

  for (where_clause in where_options) {
    candidate <- tryCatch({
      resp <- httr2::request(endpoint) %>%
        httr2::req_url_query(
          where = where_clause, outFields = "*", returnGeometry = "true",
          outSR = "4326", f = "geojson"
        ) %>%
        httr2::req_user_agent("StrategiPotensiUMKM (R Shiny)") %>%
        httr2::req_timeout(20) %>%
        httr2::req_perform()
      txt <- httr2::resp_body_string(resp)
      if (!grepl("\"features\"", txt, fixed = TRUE)) {
        stop("layanan BIG tidak mengirim data wilayah (", substr(gsub("\\s+", " ", txt), 1, 120), ")")
      }
      sf::read_sf(txt, quiet = TRUE)
    }, error = function(e) {
      last_error <<- conditionMessage(e)
      NULL
    })
    if (!is.null(candidate) && nrow(candidate) > 0) { x <- candidate; break }
    # Host tidak terjangkau: percobaan kedua hanya buang waktu.
    if (!is.null(last_error) && grepl("resolve host|Could not connect|Failed to connect|timeout|timed out|SSL", last_error, ignore.case = TRUE)) break
  }
  if (is.null(x) || nrow(x) == 0) {
    stop(if (is.null(last_error)) "BIG tidak mengembalikan fitur kecamatan Kota Bandung." else last_error)
  }

  name_field <- intersect(c("WADMKC", "NAMOBJ", "namobj", "KECAMATAN", "kecamatan"), names(x))[1]
  city_field <- intersect(c("WADMKK", "WADMKK_1", "KABKOT", "kabupaten"), names(x))[1]
  if (is.na(name_field)) stop("atribut nama kecamatan tidak ditemukan pada layanan BIG.")

  x$name <- as.character(x[[name_field]])
  if (!is.na(city_field)) {
    city_key <- normalize_name(as.character(x[[city_field]]))
    x <- x[city_key == "kotabandung", , drop = FALSE]
  }
  x <- x %>%
    filter(!is.na(name), nzchar(name), str_to_upper(name) != "KOTA BANDUNG") %>%
    mutate(name_key = normalize_name(name)) %>%
    sf::st_make_valid()

  if (nrow(x) == 0) stop("tidak ada poligon kecamatan Kota Bandung pada hasil BIG.")
  x
}

# Cadangan lokal: batas kecamatan dari gabungan batas kelurahan (non-resmi,
# tetapi total luasnya cocok dengan luas Kota Bandung, sekitar 167 km2).
read_local_boundaries <- function(path = "data/raw/bandung_kecamatan_cadangan.geojson") {
  if (!file.exists(path)) stop("file ", path, " tidak ditemukan")
  x <- sf::read_sf(path, quiet = TRUE)
  if (is.na(sf::st_crs(x))) x <- sf::st_set_crs(x, 4326)
  x <- sf::st_transform(x, 4326)
  raw_name <- stringr::str_trim(stringr::str_replace(as.character(x$name), stringr::regex("^KEC\\.?\\s*", ignore_case = TRUE), ""))
  key <- normalize_name(raw_name)
  pop <- tryCatch(read_population(), error = function(e) NULL)
  nm <- if (!is.null(pop)) pop$kecamatan[match(key, pop$name_key)] else rep(NA_character_, length(key))
  x$name <- ifelse(is.na(nm), stringr::str_to_title(raw_name), nm)
  x$name_key <- normalize_name(x$name)
  x <- x[, c("name", "name_key")]
  x <- sf::st_make_valid(x)
  if (nrow(x) == 0) stop("file cadangan kosong")
  x
}

# Ambil POI tanpa mewajibkan tag name. Query menggunakan bbox lalu dipotong
# kembali dengan poligon kecamatan agar objek dari luar kecamatan tidak masuk.
get_osm_pois <- function(poly, business_type, category, cache_env) {
  key <- paste(normalize_name(poly$name[1]), normalize_name(business_type), normalize_name(category), sep = "_")
  cache_dir <- "data/cache"
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  cache_file <- file.path(cache_dir, paste0(gsub("[^a-z0-9_]", "", key), ".rds"))
  if (exists(key, envir = cache_env, inherits = FALSE)) {
    obj <- get(key, envir = cache_env)
    if (as.numeric(difftime(Sys.time(), obj$time, units = "hours")) < 24) return(obj$data)
  }
  if (file.exists(cache_file)) {
    saved <- tryCatch(readRDS(cache_file), error = function(e) NULL)
    if (!is.null(saved) && as.numeric(difftime(Sys.time(), saved$time, units = "hours")) < 24) {
      assign(key, saved, envir = cache_env); return(saved$data)
    }
  }
  bb <- sf::st_bbox(sf::st_transform(poly, 4326))
  bbox <- paste(unname(bb["ymin"]), unname(bb["xmin"]), unname(bb["ymax"]), unname(bb["xmax"]), sep = ",")
  ql <- paste0('[out:json][timeout:90];(',
    'nwr["shop"](', bbox, ');',
    'nwr["amenity"~"restaurant|cafe|fast_food|food_court|marketplace|school|university|college|bank|hospital|clinic|pharmacy|library|fuel|parking|bus_station"](', bbox, ');',
    'nwr["office"](', bbox, ');',
    'nwr["public_transport"](', bbox, ');',
    'nwr["leisure"~"sports_centre|fitness_centre|park"](', bbox, ');',
    ');out center tags;')
  resp <- httr2::request("https://overpass-api.de/api/interpreter") %>%
    httr2::req_body_form(data = ql) %>% httr2::req_timeout(120) %>% httr2::req_retry(max_tries = 3) %>%
    httr2::req_perform()
  dat <- jsonlite::fromJSON(httr2::resp_body_string(resp), simplifyVector = FALSE)
  els <- dat$elements
  if (length(els) == 0) return(empty_pois())
  rows <- lapply(els, function(e) {
    lat <- e$lat; lon <- e$lon
    if (is.null(lat) && !is.null(e$center)) { lat <- e$center$lat; lon <- e$center$lon }
    if (is.null(lat) || is.null(lon)) return(NULL)
    z <- e$tags
    gettag <- function(n) if (!is.null(z[[n]])) as.character(z[[n]]) else ""
    data.frame(osm_type = e$type, osm_id = as.character(e$id),
      name = ifelse(nzchar(gettag("name")), gettag("name"), "Tanpa nama"),
      amenity = gettag("amenity"), shop = gettag("shop"), office = gettag("office"),
      cuisine = gettag("cuisine"), craft = gettag("craft"), healthcare = gettag("healthcare"),
      leisure = gettag("leisure"), public_transport = gettag("public_transport"),
      lat = as.numeric(lat), lon = as.numeric(lon), stringsAsFactors = FALSE)
  })
  df <- dplyr::bind_rows(rows)
  if (nrow(df) == 0) return(empty_pois())
  # Hilangkan duplikasi elemen OSM dan geometri di luar poligon.
  df <- df %>% distinct(osm_type, osm_id, .keep_all = TRUE)
  pts <- sf::st_as_sf(df, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
  poly4326 <- sf::st_transform(poly, 4326)
  pts <- pts[lengths(sf::st_intersects(pts, poly4326)) > 0, ]
  if (nrow(pts) == 0) return(empty_pois())
  pts$match_type <- classify_osm_poi(pts, business_type, category)
  pts$detail <- apply(pts %>% sf::st_drop_geometry() %>%
    select(amenity, shop, office, cuisine, craft, healthcare, leisure, public_transport), 1,
    function(v) paste(v[nzchar(v)], collapse = " · "))
  saved <- list(data = pts, time = Sys.time())
  assign(key, saved, envir = cache_env)
  try(saveRDS(saved, cache_file), silent = TRUE)
  pts
}

classify_osm_poi <- function(x, business_type, category) {
  terms <- synonym_terms(business_type, category)
  nm <- stringr::str_to_lower(x$name)
  name_match <- if (length(terms)) stringr::str_detect(nm, stringr::regex(paste(terms, collapse = "|"), ignore_case = TRUE)) else rep(FALSE, nrow(x))
  # Kecocokan tag yang eksplisit hanya digunakan untuk tipe usaha yang punya
  # pemetaan OSM yang cukup spesifik; bukan semua tempat dalam kategori.
  tag_match <- rep(FALSE, nrow(x))
  type_key <- normalize_name(business_type)
  if (type_key %in% c("ayamgeprek", "ayamgoreng", "friedchicken"))
    tag_match <- x$amenity %in% c("restaurant", "fast_food") & stringr::str_detect(x$cuisine, "chicken|ayam", negate = FALSE)
  if (type_key %in% c("coffeeshop", "kedaikopi", "kopi"))
    tag_match <- x$amenity %in% c("cafe", "restaurant") & stringr::str_detect(paste(x$cuisine, x$name), "coffee|kopi|cafe|kafe", negate = FALSE)
  direct <- name_match | tag_match
  category <- stringr::str_to_lower(category)
  facility <- if (category == "kuliner") x$amenity %in% c("marketplace", "school", "university", "college", "bank", "hospital", "clinic", "library", "bus_station", "parking") else
    x$amenity %in% c("marketplace", "school", "university", "college", "bank", "hospital", "clinic", "library", "bus_station", "parking") | x$leisure %in% c("park", "sports_centre", "fitness_centre")
  related <- if (category == "kuliner") x$amenity %in% c("restaurant", "cafe", "fast_food", "food_court") else
    if (category == "perdagangan") nzchar(x$shop) else
    if (category == "jasa") nzchar(x$office) | nzchar(x$craft) | nzchar(x$healthcare) else
    if (category == "fashion") x$shop %in% c("clothes", "shoes", "fashion", "jewelry", "boutique") else
    if (category == "kecantikan") x$shop %in% c("beauty", "hairdresser", "cosmetics") | x$amenity == "beauty_salon" else
    if (category == "otomotif") x$shop %in% c("car", "car_repair", "motorcycle", "tyres", "car_parts") | x$amenity == "fuel" else
    if (category == "pendidikan") x$amenity %in% c("school", "university", "college", "language_school") else rep(FALSE, nrow(x))
  ifelse(direct, "Pesaing teridentifikasi (kecocokan jenis)",
    ifelse(related, "Usaha sejenis/kategori terkait", ifelse(facility, "Fasilitas pendukung", "Objek lain")))
}

empty_pois <- function() {
  d <- data.frame(osm_type = character(), osm_id = character(), name = character(),
    amenity = character(), shop = character(), office = character(), cuisine = character(),
    craft = character(), healthcare = character(), leisure = character(), public_transport = character(),
    lat = numeric(), lon = numeric(), match_type = character(), detail = character())
  sf::st_as_sf(d, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
}

normalize_name <- function(x) stringr::str_to_lower(as.character(x)) %>% stringr::str_replace_all("[^a-z0-9]", "")

synonym_terms <- function(type, category) {
  t <- stringr::str_to_lower(stringr::str_trim(type))
  aliases <- list(
    "ayam geprek" = c("ayam geprek", "geprek"), "ayam goreng" = c("ayam goreng", "fried chicken", "ayam bakar"),
    "coffee shop" = c("coffee shop", "coffee", "kopi", "cafe", "kafe"), "kedai kopi" = c("kedai kopi", "coffee", "kopi", "cafe", "kafe"),
    "seblak" = c("seblak"), "bakso" = c("bakso", "baso"), "martabak" = c("martabak"),
    "laundry sepatu" = c("laundry sepatu", "shoe laundry", "cuci sepatu"),
    "barbershop" = c("barbershop", "barber"), "laundry" = c("laundry", "binatu"),
    "salon" = c("salon", "hairdresser"), "minimarket" = c("minimarket", "convenience store", "mart"),
    "apotek" = c("apotek", "pharmacy"), "bengkel motor" = c("bengkel motor", "motorcycle repair", "bengkel"),
    "toko pakaian" = c("toko pakaian", "clothes", "fashion", "boutique")
  )
  if (t %in% names(aliases)) return(aliases[[t]])
  if (nchar(t) >= 4) return(t)
  character()
}

# ---------------------------------------------------------------------------
# Dataset lokal Google Maps (data/raw/umkm_gmaps_bandung.csv)
# Berasal dari Dataset_UMKM_Bandung_Revisi.xlsx. Kolom `kecamatan` diambil dari
# alamat. Sebagian baris tidak punya koordinat (tetap dihitung, tidak dipetakan).
# ---------------------------------------------------------------------------
read_gmaps_umkm <- function(path = "data/raw/umkm_gmaps_bandung.csv") {
  if (!file.exists(path)) return(NULL)
  x <- readr::read_csv(path, show_col_types = FALSE, progress = FALSE)
  required <- c("kategori", "jenis_fnb", "nama", "alamat", "kecamatan", "longitude", "latitude", "place_id", "rating")
  if (!all(required %in% names(x))) stop("Kolom dataset Google Maps tidak lengkap. Periksa ", path)
  x$name_key <- normalize_name(x$kecamatan)
  x
}

# Kategori aplikasi untuk tiap kategori pada dataset Google Maps.
gmaps_app_category <- function(kategori) {
  k <- stringr::str_to_lower(kategori)
  dplyr::case_when(
    k %in% c("coffee shop", "food court", "food store", "food and beverages") ~ "kuliner",
    k == "laundry" ~ "jasa",
    k %in% c("beauty salon", "barber shop") ~ "kecantikan",
    TRUE ~ "lainnya"
  )
}

# Ambil data Google Maps untuk satu kecamatan, beri label sama seperti OSM.
# Baris yang tidak cocok jenis maupun kategorinya tidak dimasukkan.
get_gmaps_pois <- function(poly, business_type, category) {
  g <- tryCatch(read_gmaps_umkm(), error = function(e) NULL)
  if (is.null(g)) return(NULL)
  g <- g[!is.na(g$name_key) & g$name_key == normalize_name(poly$name[1]), , drop = FALSE]
  if (nrow(g) == 0) return(NULL)

  terms <- synonym_terms(business_type, category)
  text <- stringr::str_to_lower(paste(g$nama, g$jenis_fnb))
  direct <- if (length(terms)) Reduce(`|`, lapply(terms, function(t) stringr::str_detect(text, stringr::fixed(t)))) else rep(FALSE, nrow(g))
  related <- gmaps_app_category(g$kategori) == stringr::str_to_lower(category)
  keep <- direct | related
  g <- g[keep, , drop = FALSE]
  direct <- direct[keep]
  if (nrow(g) == 0) return(NULL)

  g$match_type <- ifelse(direct, "Pesaing teridentifikasi (kecocokan jenis)", "Usaha sejenis/kategori terkait")
  g$has_coord <- is.finite(g$latitude) & is.finite(g$longitude)
  rating_txt <- ifelse(is.finite(g$rating), paste0("rating ", g$rating), NA_character_)
  g$detail <- vapply(seq_len(nrow(g)), function(i) {
    paste(stats::na.omit(c(g$jenis_fnb[i], rating_txt[i], "Google Maps")), collapse = " \u00b7 ")
  }, character(1))

  # Baris tanpa koordinat memakai titik di dalam poligon agar tetap bisa dihitung;
  # peta menyaringnya lewat kolom has_coord.
  fallback <- sf::st_coordinates(sf::st_point_on_surface(sf::st_union(sf::st_transform(poly, 4326))))
  g$lon <- ifelse(g$has_coord, g$longitude, fallback[1, "X"])
  g$lat <- ifelse(g$has_coord, g$latitude, fallback[1, "Y"])

  out <- data.frame(
    osm_type = "gmaps", osm_id = as.character(g$place_id), name = g$nama,
    amenity = "", shop = "", office = "", cuisine = "", craft = "", healthcare = "",
    leisure = "", public_transport = "", lat = as.numeric(g$lat), lon = as.numeric(g$lon),
    stringsAsFactors = FALSE
  )
  out$match_type <- g$match_type
  out$detail <- g$detail
  out$has_coord <- g$has_coord
  out$sumber <- "Google Maps"
  sf::st_as_sf(out, coords = c("lon", "lat"), crs = 4326, remove = FALSE)
}

# Gabungan OSM + Google Maps. Dipakai oleh Analisis Lokasi dan Perbandingan.
# Jika sebuah usaha Google Maps bernama sama dengan objek OSM, versi OSM dipakai.
get_pois_combined <- function(poly, business_type, category, cache_env) {
  osm <- get_osm_pois(poly, business_type, category, cache_env)
  if (!"has_coord" %in% names(osm)) osm$has_coord <- rep(TRUE, nrow(osm))
  if (!"sumber" %in% names(osm)) osm$sumber <- rep("OpenStreetMap", nrow(osm))
  gm <- tryCatch(get_gmaps_pois(poly, business_type, category), error = function(e) NULL)
  if (is.null(gm) || nrow(gm) == 0) return(osm)
  osm_names <- normalize_name(osm$name[osm$name != "Tanpa nama"])
  gm <- gm[!(normalize_name(gm$name) %in% osm_names), , drop = FALSE]
  if (nrow(gm) == 0) return(osm)
  dplyr::bind_rows(osm, gm[, names(osm)])
}
