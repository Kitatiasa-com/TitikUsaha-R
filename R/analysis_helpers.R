# Reusable UI helpers for TitikUsaha
# Catatan: logika analisis (normalisasi nama, sinonim, daftar kecamatan) tidak diubah.
# Yang diperbarui: tampilan dan bahasa (copywriting) yang ramah untuk pemilik usaha pemula.

normalize_name <- function(x) {
  x %>% stringr::str_to_lower() %>% stringr::str_replace_all("[^a-z0-9]", "")
}

synonym_terms <- function(type, category) {
  t <- stringr::str_to_lower(stringr::str_trim(type))
  aliases <- list(
    "ayam geprek" = c("ayam geprek", "geprek"),
    "coffee shop" = c("coffee shop", "coffee", "kopi", "cafe", "kafe"),
    "kedai kopi" = c("kedai kopi", "coffee", "kopi", "cafe", "kafe"),
    "seblak" = c("seblak"),
    "bakso" = c("bakso", "baso"),
    "martabak" = c("martabak"),
    "laundry sepatu" = c("laundry sepatu", "shoe laundry", "cuci sepatu"),
    "barbershop" = c("barbershop", "barber"),
    "laundry" = c("laundry", "binatu")
  )
  if (t %in% names(aliases)) return(aliases[[t]])
  if (nchar(t) >= 4) return(c(t))
  character()
}

# ---- Pilihan & format -------------------------------------------------------

# Nilai (kanan) dipakai oleh logika klasifikasi dan tidak boleh diubah.
category_choices <- c(
  "Kuliner (makanan & minuman)" = "Kuliner",
  "Perdagangan (toko & jualan)" = "Perdagangan",
  "Jasa (laundry, bengkel, kantor, dll.)" = "Jasa",
  "Fashion (pakaian, sepatu, aksesori)" = "Fashion",
  "Kecantikan (salon, barbershop)" = "Kecantikan",
  "Otomotif (bengkel, suku cadang)" = "Otomotif",
  "Pendidikan (kursus, les)" = "Pendidikan",
  "Lainnya" = "Lainnya"
)

# Angka gaya Indonesia: 12.124 / 39,6
fmt_id <- function(x, digits = 0) {
  scales::number(x, accuracy = 10^(-digits), big.mark = ".", decimal.mark = ",")
}

# Nama kelompok objek untuk pembaca awam (nilai asli tetap dipakai di logika).
match_labels <- c(
  "Pesaing teridentifikasi (kecocokan jenis)" = "Usaha serupa",
  "Usaha sejenis/kategori terkait" = "Usaha sekategori",
  "Fasilitas pendukung" = "Tempat ramai & fasilitas",
  "Objek lain" = "Lainnya"
)

style_plotly <- function(p) {
  p %>%
    plotly::layout(font = list(family = "Plus Jakarta Sans, Inter, sans-serif", color = "#171B18")) %>%
    plotly::config(displayModeBar = FALSE)
}

# ---- Komponen kecil ---------------------------------------------------------

value_card <- function(label, value, sub, variant = "plain", icon_name = "chart-simple") {
  div(
    class = paste("metric-card", variant),
    div(class = "metric-icon", icon(icon_name)),
    div(class = "metric-label", label),
    div(class = "metric-value", value),
    div(class = "metric-sub", sub)
  )
}

empty_state <- function(icon_name, title, text) {
  div(class = "empty-state",
    div(class = "empty-icon", icon(icon_name)),
    h4(title),
    p(text)
  )
}

# The local population table is the reliable first source for the 30 district
# names. BIG geometry is used for spatial processing, not as the only source
# that can populate the location controls.
district_options <- function(boundaries = NULL) {
  remote_names <- if (!is.null(boundaries) && "name" %in% names(boundaries)) {
    as.character(boundaries$name)
  } else {
    character()
  }
  local_names <- tryCatch(as.character(read_population()$kecamatan), error = function(e) character())
  values <- if (length(remote_names)) remote_names else local_names
  values <- values[nzchar(values) & !is.na(values)]
  if (length(remote_names)) values <- stringr::str_to_title(stringr::str_to_lower(values))
  sort(unique(values))
}

searchable_district_input <- function(input_id, label, choices, selected = NULL,
                                      placeholder = "Ketik nama kecamatan...") {
  # An explicit empty first choice makes the prompt a true placeholder and
  # prevents Shiny from silently preselecting the first district (Andir).
  input_choices <- c("Pilih kecamatan" = "", choices)
  selected_value <- if (is.null(selected) || length(selected) == 0 || !nzchar(as.character(selected[[1]]))) "" else selected[[1]]
  selectizeInput(
    input_id, label,
    choices = input_choices,
    selected = selected_value,
    width = "100%",
    options = list(
      placeholder = placeholder,
      create = FALSE,
      maxOptions = 100,
      closeAfterSelect = TRUE,
      allowEmptyOption = TRUE,
      noResultsText = "Kecamatan tidak ditemukan"
    )
  )
}

# ---- Beranda ----------------------------------------------------------------

home_ui <- function() {
  pop <- tryCatch(read_population(), error = function(e) NULL)
  tot <- tryCatch(read_umkm_total() %>% dplyr::arrange(tahun), error = function(e) NULL)

  n_kec <- if (!is.null(pop)) nrow(pop) else 30
  top4 <- if (!is.null(pop)) pop %>% dplyr::arrange(dplyr::desc(jumlah_penduduk)) %>% head(4) else NULL

  latest <- if (!is.null(tot) && nrow(tot)) tot[nrow(tot), ] else NULL
  first  <- if (!is.null(tot) && nrow(tot)) tot[1, ] else NULL
  growth_abs <- if (!is.null(latest)) latest$jumlah_umkm - first$jumlah_umkm else NA
  growth_pct <- if (!is.null(latest)) (latest$jumlah_umkm / first$jumlah_umkm - 1) * 100 else NA

  bars <- if (!is.null(top4)) {
    mx <- max(top4$jumlah_penduduk)
    lapply(seq_len(nrow(top4)), function(i) {
      div(class = "bar-row",
        div(class = "bar-top", span(top4$kecamatan[i]), span(fmt_id(top4$jumlah_penduduk[i]))),
        div(class = "bar-track", div(class = paste0("bar-fill tone", i),
                                     style = paste0("width:", round(top4$jumlah_penduduk[i] / mx * 100), "%")))
      )
    })
  } else NULL

  total_pop <- if (!is.null(pop)) sum(pop$jumlah_penduduk) else NA

  tagList(
    div(class = "greet",
      div(class = "greet-text",
        h1("Mau buka usaha di mana?"),
        p("Cek penduduk, usaha serupa, dan tempat ramai di tiap kecamatan Bandung sebelum menyewa tempat.")
      ),
      div(class = "stat-chips",
        if (!is.null(latest)) div(class = "stat-chip sc-butter",
          span(class = "sc-ico", icon("shop")),
          div(strong(fmt_id(latest$jumlah_umkm)), span(paste0("usaha mikro, ", latest$tahun)))),
        div(class = "stat-chip sc-lav",
          span(class = "sc-ico", icon("map-location-dot")),
          div(strong(n_kec), span("kecamatan"))),
        if (is.finite(total_pop)) div(class = "stat-chip sc-lime",
          span(class = "sc-ico", icon("users")),
          div(strong(fmt_id(total_pop)), span("penduduk")))
      )
    ),

    div(class = "home-grid",
      div(class = "home-main",
        div(class = "feature-card",
          div(class = "feature-art", icon("location-dot")),
          div(class = "feature-body",
            span(class = "pill pill-lime", "Mulai di sini"),
            h3("Cek satu kecamatan"),
            p("Tulis usahamu, pilih kecamatan, lalu lihat penduduk, kepadatan, dan usaha serupa di peta."),
            div(class = "hero-actions",
              actionButton("go_analysis", "Mulai cek lokasi", icon = icon("location-dot"), class = "btn btn-primary"),
              actionButton("go_guide", "Cara membaca hasil", class = "btn btn-outline-dark")
            )
          )
        ),
        div(class = "block-title",
          h3("Cara kerjanya"),
          span(class = "block-note", "4 langkah singkat")
        ),
        div(class = "steps-grid",
          step_card(1, "Ceritakan usahamu", "Misalnya ayam geprek, laundry, atau coffee shop.", "orange", "pen-to-square"),
          step_card(2, "Pilih kecamatan", "Ada 30 kecamatan di Kota Bandung. Bisa dicari dengan mengetik.", "forest", "map-location-dot"),
          step_card(3, "Baca hasilnya", "Penduduk, usaha serupa, dan tempat ramai, lengkap dengan peta.", "lav", "chart-simple"),
          step_card(4, "Bandingkan, lalu survei", "Bandingkan beberapa kecamatan, lalu datangi lokasinya.", "lime", "code-compare")
        ),
        card(class = "panel-card home-trend-card",
          card_header("Usaha mikro di Kota Bandung terus bertambah"),
          p(class = "card-lead", "Jumlah per tahun untuk seluruh Kota Bandung, bukan per kecamatan."),
          plotlyOutput("umkm_trend", height = "280px")
        )
      ),
      div(class = "home-side",
        card(class = "panel-card side-card",
          card_header(div(class = "card-heading-wrap", span("Penduduk terbanyak"), span(class = "pill pill-lav", "Top 4"))),
          bars,
          div(class = "fc-foot", "Data kependudukan Semester II 2024")
        ),
        if (!is.null(latest)) div(class = "trend-tile",
          div(class = "tile-kicker", paste0("Sejak ", first$tahun)),
          div(class = "tile-big", paste0("+", fmt_id(growth_abs))),
          div(class = "tile-text", paste0("usaha mikro baru tercatat, naik sekitar ", fmt_id(growth_pct, 1), "%.")),
          div(class = "tile-note", "Makin ramai yang berusaha, makin penting memilih lokasi dengan teliti.")
        ),
        div(class = "tip-card",
          span(class = "tip-ico", icon("lightbulb")),
          div(strong("Ingat"), p("Ini penyaringan awal. Survei langsung tetap perlu sebelum menyewa tempat."))
        )
      )
    )
  )
}

step_card <- function(n, title, desc, tone = "orange", ico = "circle") {
  div(class = paste("step-card", paste0("tone-", tone)),
    div(class = "blob-corner", icon(ico)),
    span(class = "pill pill-step", paste("Langkah", n)),
    div(class = "step-body", h4(title), p(desc))
  )
}

# ---- Analisis Lokasi --------------------------------------------------------

analysis_ui <- function(status, boundaries, values = list()) {
  districts <- district_options(boundaries)
  selected_district <- values$district
  if (is.null(selected_district) || length(selected_district) == 0 || !nzchar(as.character(selected_district[[1]]))) {
    selected_district <- NULL
  } else {
    selected_index <- match(normalize_name(selected_district[[1]]), normalize_name(districts))
    selected_district <- if (is.na(selected_index)) NULL else districts[[selected_index]]
  }

  tagList(
    div(class = "page-heading",
      h2("Cek potensi lokasi usahamu"),
      p("Jawab tiga pertanyaan singkat di bawah. Kamu akan melihat berapa banyak penduduk, usaha serupa, dan tempat ramai di kecamatan pilihanmu.")
    ),
    card(class = "panel-card input-panel",
      card_header(div(class = "card-heading-wrap",
        span("Ceritakan rencana usahamu"),
        span(class = "card-heading-note", "Cukup 3 isian")
      )),
      div(class = "form-grid form-grid-analysis",
        div(class = "form-field",
          textInput("business_type", "1. Usaha apa yang mau kamu buka?",
            value = if (is.null(values$business_type)) "" else values$business_type,
            placeholder = "Contoh: ayam geprek", width = "100%"),
          div(class = "field-hint", "Tulis yang spesifik, misalnya ayam geprek, laundry kiloan, atau kedai kopi.")
        ),
        div(class = "form-field",
          selectInput("business_category", "2. Masuk kategori apa?",
            choices = category_choices,
            selected = if (is.null(values$business_category)) "Kuliner" else values$business_category,
            width = "100%"),
          div(class = "field-hint", "Pilih yang paling mendekati usahamu.")
        ),
        div(class = "form-field",
          searchable_district_input("district", "3. Di kecamatan mana?", districts, selected_district),
          div(class = "field-hint", "Ketik namanya untuk mencari. Tersedia 30 kecamatan di Kota Bandung.")
        )
      ),
      div(class = "form-footer",
        div(class = "source-status-actions",
          div(class = "source-status", icon("circle-info"), status),
          if (is.null(boundaries)) actionButton("retry_boundaries", "Muat ulang peta batas", class = "btn btn-sm btn-outline-dark")
        ),
        actionButton("run_analysis", "Cek potensi lokasi", icon = icon("magnifying-glass"), class = "btn btn-accent")
      )
    ),
    uiOutput("analysis_results", class = "page-stack")
  )
}

# ---- Perbandingan -----------------------------------------------------------

comparison_ui <- function(status, boundaries, ids, values = list()) {
  districts <- district_options(boundaries)
  tagList(
    div(class = "page-heading",
      h2("Mana kecamatan yang lebih cocok?"),
      p("Pilih 2 sampai 6 kecamatan, lalu lihat perbandingannya untuk jenis usaha yang sama. Cocok kalau kamu masih bingung memilih antara beberapa lokasi.")
    ),
    card(class = "panel-card input-panel comparison-input-panel",
      card_header(div(class = "card-heading-wrap",
        span("Usaha apa yang mau dibandingkan?"),
        span(class = "card-heading-note", "Berlaku untuk semua lokasi")
      )),
      div(class = "form-grid form-grid-two",
        div(class = "form-field",
          textInput("comparison_type", "Jenis usaha",
            value = if (is.null(values$type)) "" else values$type,
            placeholder = "Contoh: ayam geprek", width = "100%")
        ),
        div(class = "form-field",
          selectInput("comparison_category", "Kategori",
            choices = category_choices,
            selected = if (is.null(values$category)) "Kuliner" else values$category,
            width = "100%")
        )
      ),
      div(class = "location-section-heading",
        div(
          h4("Pilih kecamatan yang mau dibandingkan"),
          p("Pilih minimal dua kecamatan yang berbeda.")
        ),
        span(class = "location-count", paste(length(ids), "dari 6 kecamatan"))
      ),
      uiOutput("comparison_inputs"),
      div(class = "form-footer comparison-form-footer",
        div(class = "comparison-actions",
          actionButton("add_location", "+ Tambah kecamatan", class = "btn btn-outline-dark",
            disabled = length(ids) >= 6)
        ),
        div(class = "comparison-submit-group",
          div(class = "source-status-actions",
            div(class = "source-status", icon("circle-info"), status),
            if (is.null(boundaries)) actionButton("retry_boundaries", "Muat ulang peta", class = "btn btn-sm btn-outline-dark")
          ),
          actionButton("run_comparison", "Bandingkan sekarang", icon = icon("code-compare"), class = "btn btn-accent")
        )
      )
    ),
    uiOutput("comparison_results", class = "page-stack")
  )
}

# ---- Panduan ----------------------------------------------------------------

panduan_ui <- function() {
  tagList(
    div(class = "page-heading",
      h2("Panduan membaca hasil"),
      p("Bingung dengan angka-angkanya? Di sini dijelaskan arti tiap hasil. Cara memakai aplikasi ada di Beranda.")
    ),
    card(class = "panel-card", card_header("Arti istilah di hasil"),
      div(class = "glossary-grid",
        div(class = "glossary-item", h5("Jumlah penduduk"), p("Berapa orang tinggal di kecamatan itu. Belum tentu semuanya calon pembeli.")),
        div(class = "glossary-item", h5("Kepadatan"), p("Jumlah penduduk dibagi luas wilayah, satuannya orang per km². Makin besar, makin padat.")),
        div(class = "glossary-item", h5("Usaha serupa"), p("Tempat di peta yang nama atau jenisnya cocok dengan usahamu. Ini calon pesaing terdekat.")),
        div(class = "glossary-item", h5("Usaha sekategori"), p("Usaha lain di kategori yang sama, misalnya sesama kuliner. Belum tentu pesaing langsung.")),
        div(class = "glossary-item", h5("Tempat ramai & fasilitas"), p("Pasar, sekolah, kampus, bank, rumah sakit, terminal, parkir, taman, dan tempat olahraga.")),
        div(class = "glossary-item", h5("Titik di peta"), p("Lokasi yang tercatat di OpenStreetMap. Usaha yang belum dipetakan tidak akan muncul."))
      )
    ),
    card(class = "panel-card", card_header("Pertanyaan yang sering muncul"),
      accordion(open = FALSE,
        accordion_panel("Apakah jumlah penduduk sama dengan jumlah calon pembeli?",
          "Bukan. Angka penduduk termasuk anak-anak dan orang yang mungkin bukan target usahamu. Pakai angka ini sebagai gambaran keramaian saja."),
        accordion_panel("Kenapa usaha di dekat rumahku tidak muncul di peta?",
          "Peta terbuka diisi oleh relawan, jadi belum semua usaha tercatat. Warung kecil atau usaha tanpa nama di peta bisa terlewat."),
        accordion_panel("Kalau usaha serupa yang terdata 0, berarti tidak ada saingan?",
          "Belum tentu. Bisa jadi memang belum ada, bisa juga belum dipetakan. Cek langsung ke lokasi sebelum mengambil keputusan."),
        accordion_panel("Kenapa jumlah UMKM tidak ditampilkan per kecamatan?",
          "Data resmi yang tersedia hanya sampai tingkat kota. Angkanya tidak kami bagi sendiri ke tiap kecamatan karena bisa menyesatkan."),
        accordion_panel("Kenapa hasilnya lama muncul?",
          "Aplikasi mengambil data terbaru dari layanan peta di internet. Hasil yang sudah pernah diambil disimpan di komputermu selama 24 jam, jadi pengecekan ulang lebih cepat.")
      )
    ),
    card(class = "panel-card", card_header("Yang perlu kamu ingat"),
      tags$ul(
        tags$li("Hasil ini penyaringan awal, bukan ramalan omzet, keuntungan, atau jaminan usaha pasti berhasil."),
        tags$li("Angka UMKM hanya tersedia untuk seluruh kota, tidak per kecamatan."),
        tags$li("Peta terbuka belum tentu memuat semua usaha dan fasilitas."),
        tags$li("Selalu survei langsung sebelum menyewa tempat: cek jam ramai, harga sewa, parkir, dan usaha di sekitar.")
      )
    )
  )
}

flow_step <- function(n, title, desc) {
  div(class = "flow-step",
    span(class = "flow-num", n),
    h5(title),
    p(desc)
  )
}

# ---- Tentang ----------------------------------------------------------------

about_ui <- function() {
  tagList(
    div(class = "page-heading",
      h2("Tentang aplikasi"),
      p("Siapa yang membuat, untuk apa aplikasi ini dibuat, dan dari mana datanya.")
    ),
    card(class = "panel-card", card_header("Untuk apa aplikasi ini?"),
      p("TitikUsaha membantu calon pelaku usaha di Kota Bandung menyaring pilihan lokasi. Aplikasi menggabungkan jumlah penduduk, usaha yang sudah terpetakan, dan tempat ramai di sekitar, lalu menampilkannya dengan sederhana."),
      p(class = "small-note", "Aplikasi ini alat bantu keputusan awal. Aplikasi tidak meramal omzet, keuntungan, atau jumlah pembeli.")),
    card(class = "panel-card", card_header("Sumber data"),
      tags$ul(
        tags$li(tags$a(href = "https://disdukcapil.bandung.go.id/api/public/uploads/buku-profil/PROFIL_PERKEMABANGAN_KEPENDUDUKAN_KOTA_BANDUNG_2025.pdf", target = "_blank", "Profil Perkembangan Kependudukan Kota Bandung 2025"), ": jumlah penduduk tiap kecamatan (data Semester II 2024)."),
        tags$li(tags$a(href = "https://opendata.bandung.go.id/dataset/jumlah-usaha-mikro-di-kota-bandung", target = "_blank", "Open Data Kota Bandung: jumlah usaha mikro"), ": total usaha mikro se-Kota Bandung tahun 2022 sampai 2025."),
        tags$li(tags$a(href = "https://opendata.bandung.go.id/dataset/jumlah-usaha-mikro-berdasarkan-jenis-usaha-di-kota-bandung", target = "_blank", "Open Data Kota Bandung: usaha mikro menurut jenis usaha"), ": pembagian per kategori untuk seluruh kota."),
        tags$li(tags$a(href = "https://geoservices.big.go.id/rbi/rest/services/BATASWILAYAH/BATAS_KECAMATAN_AR/MapServer", target = "_blank", "Badan Informasi Geospasial (BIG)"), ": batas wilayah kecamatan. Jika layanan BIG tidak bisa dihubungi, aplikasi memakai batas cadangan hasil gabungan batas kelurahan (bukan data resmi, bentuknya perkiraan)."),
        tags$li(tags$a(href = "https://www.openstreetmap.org/", target = "_blank", "OpenStreetMap"), ": peta terbuka yang diisi relawan, sumber lokasi usaha dan tempat ramai.")
      )
    ),
    card(class = "panel-card", card_header("Tim pembuat"),
         div(class = "profile-grid",
             div(class = "profile-placeholder",
                 img(src = "marwa.jpeg", class = "profile-photo"),
                 h5("Marwa Aulia Lukman"),
                 p("2403029")
             ),
             div(class = "profile-placeholder",
                 img(src = "ipul.jpeg", class = "profile-photo"),
                 h5("Saifulloh Fattah Bintoro"),
                 p("2408256")
             ),
             div(class = "profile-placeholder",
                 img(src = "vina.png", class = "profile-photo"),
                 h5("Vina Nur Nisa"),
                 p("2408200")
             ),
             div(class = "profile-placeholder",
                 img(src = "dosen.png", class = "profile-photo"),
                 h5("Dr. Muh. Asriadi AM, S.Pd., M.Pd."),
                 p("Dosen Pengampu Probabilitas dan Statistika")
             )
         )
    )
  )
}

# Ubah pesan error teknis jadi bahasa yang dimengerti pengguna.
friendly_error <- function(msg) {
  if (grepl("timeout|timed out|resolve host|Could not connect|Failed to connect|SSL|curl|HTTP 5|HTTP 429|429|503|504", msg, ignore.case = TRUE))
    return("Layanan data di internet sedang lambat atau tidak bisa dihubungi. Periksa koneksi internetmu, tunggu satu dua menit, lalu coba lagi.")
  msg
}

# ---------------------------------------------------------------------------
# Kesimpulan awal: berpotensi atau tidak (aturan sederhana, bukan prediksi)
# ---------------------------------------------------------------------------
# Posisi penduduk dan kepadatan sebuah kecamatan dibanding 30 kecamatan lain
# (0 = terendah, 1 = tertinggi).
benchmark_percentiles <- function(population, density, boundaries) {
  out <- list(pop_pct = NA_real_, dens_pct = NA_real_)
  pops <- tryCatch(read_population(), error = function(e) NULL)
  if (is.null(pops) || !is.finite(population)) return(out)
  out$pop_pct <- mean(pops$jumlah_penduduk <= population, na.rm = TRUE)
  if (!is.null(boundaries) && is.finite(density)) {
    try({
      areas <- as.numeric(sf::st_area(sf::st_transform(boundaries, 32748))) / 1e6
      names(areas) <- boundaries$name_key
      dens_all <- pops$jumlah_penduduk / areas[pops$name_key]
      out$dens_pct <- mean(dens_all <= density, na.rm = TRUE)
    }, silent = TRUE)
  }
  out
}

# Memberi tanda +1 / 0 / -1 pada empat sinyal, lalu merangkum menjadi satu
# kesimpulan dengan alasannya. Ambang batas adalah aturan praktis, bukan hasil
# model statistik, dan tidak memprediksi omzet atau keberhasilan usaha.
assess_potential <- function(r) {
  reasons <- list(); pts <- 0
  add <- function(sign, text) { pts <<- pts + sign; reasons[[length(reasons) + 1]] <<- list(sign = sign, text = text) }

  # 1. Penduduk
  if (is.finite(r$pop_pct)) {
    if (r$pop_pct >= 0.6) add(1, paste0("Penduduknya termasuk banyak (sekitar ", fmt_id(r$population), " orang, di atas sebagian besar kecamatan lain di Bandung), jadi calon pembeli di sekitar cukup banyak."))
    else if (r$pop_pct <= 0.3) add(-1, paste0("Penduduknya termasuk sedikit (sekitar ", fmt_id(r$population), " orang) dibanding kecamatan lain, jadi pembeli dari warga sekitar terbatas."))
    else add(0, paste0("Jumlah penduduknya sedang (sekitar ", fmt_id(r$population), " orang) dibanding kecamatan lain di Bandung."))
  }
  # 2. Kepadatan
  if (is.finite(r$dens_pct)) {
    if (r$dens_pct >= 0.6) add(1, "Wilayahnya padat penduduk, sehingga biasanya lebih mudah menjangkau banyak orang dalam jarak dekat.")
    else if (r$dens_pct <= 0.3) add(-1, "Wilayahnya tidak terlalu padat, jadi pembeli lebih tersebar dan jarak antarrumah lebih jauh.")
    else add(0, "Kepadatan penduduknya sedang.")
  }
  # 3. Tempat ramai
  n_support <- nrow(r$support)
  if (n_support >= 8) add(1, paste0("Ada ", n_support, " tempat ramai atau fasilitas umum (sekolah, kampus, pasar, bank, dan sejenisnya) yang bisa mendatangkan pengunjung."))
  else if (n_support <= 1) add(-1, "Hampir tidak ada tempat ramai atau fasilitas umum yang terdata, sehingga arus pengunjung dari luar lingkungan sekitar mungkin kecil.")
  else add(0, paste0("Terdata ", n_support, " tempat ramai atau fasilitas umum di kecamatan ini."))
  # 4. Persaingan
  n_direct <- nrow(r$direct)
  if (n_direct == 0) add(0, "Belum ada usaha serupa yang terdata. Ini bisa berarti peluang, tetapi bisa juga datanya belum lengkap, jadi tetap cek langsung di lapangan.")
  else if (n_direct <= 5) add(1, paste0("Terdata ", n_direct, " usaha serupa. Artinya sudah ada permintaan, tetapi persaingannya belum terlalu padat."))
  else if (n_direct <= 10) add(0, paste0("Terdata ", n_direct, " usaha serupa. Persaingannya sedang, jadi usahamu perlu punya pembeda."))
  else add(-1, paste0("Terdata ", n_direct, " usaha serupa. Persaingannya ketat, jadi butuh pembeda yang jelas atau lokasi yang benar-benar strategis."))

  level <- if (length(reasons) < 3) "unknown" else if (pts >= 2) "tinggi" else if (pts >= 0) "sedang" else "rendah"
  headline <- switch(level,
    tinggi = "Berpotensi untuk dicoba",
    sedang = "Cukup berpotensi, perlu dicek lebih lanjut",
    rendah = "Kurang berpotensi, perlu pertimbangan matang",
    "Belum bisa disimpulkan")
  summary <- switch(level,
    tinggi = paste0("Dari data yang ada, Kecamatan ", r$district, " tampak cocok untuk membuka usaha ", r$business, ". Sebagian besar sinyalnya mendukung."),
    sedang = paste0("Kecamatan ", r$district, " punya sebagian sinyal yang mendukung usaha ", r$business, ", tetapi ada hal yang perlu dicek sebelum memutuskan."),
    rendah = paste0("Dari data yang ada, sinyal untuk usaha ", r$business, " di Kecamatan ", r$district, " belum kuat. Pertimbangkan kecamatan lain atau pastikan usahamu punya keunggulan."),
    "Data yang tersedia belum cukup untuk menyimpulkan.")
  list(level = level, headline = headline, summary = summary, reasons = reasons, points = pts,
       note = "Kesimpulan ini memakai aturan sederhana dari jumlah penduduk, kepadatan, tempat ramai, dan usaha serupa yang terdata. Ini bukan prediksi omzet atau jaminan keberhasilan. Data usaha berasal dari OpenStreetMap dan dataset Google Maps yang belum mencakup semua usaha, jadi survei lapangan tetap perlu.")
}
