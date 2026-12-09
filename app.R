# TitikUsaha - cek potensi lokasi usaha di Bandung
# R Shiny + bslib | Data Bandung berbasis sumber publik terverifikasi

library(shiny)
library(bslib)
library(dplyr)
library(tidyr)
library(readr)
library(stringr)
library(ggplot2)
library(plotly)
library(leaflet)
library(sf)
library(httr2)
library(jsonlite)
library(DT)
library(scales)

source("R/data_sources.R")
source("R/analysis_helpers.R")
source("R/report_pdf.R")
source("R/auth.R")
source("R/landing_ui.R")

theme_app <- bs_theme(
  version = 5, bootswatch = "minty",
  primary = "#214E3D", secondary = "#C7D9C5",
  bg = "#F8F7F0", fg = "#242923",
  base_font = font_google("Plus Jakarta Sans"),
  heading_font = font_google("Space Grotesk")
)

ui <- tagList(
  tags$head(
    tags$link(rel = "stylesheet", type = "text/css", href = "styles.css"),
    tags$link(rel = "stylesheet", type = "text/css", href = "landing.css"),
    tags$link(rel = "icon", type = "image/svg+xml", href = "logo.svg"),
    tags$script(src = "gate.js"),
    tags$script(HTML("$(function() { Shiny.addCustomMessageHandler('scrollTop', function(message) { var l = document.querySelector('#app-shell .bslib-sidebar-layout'); if (l) l.scrollTo({ top: 0, behavior: 'smooth' }); window.scrollTo({ top: 0, behavior: 'smooth' }); }); });"))
  ),
gate_ui(),
div(id = "app-shell",
# Navbar atas dibuat sendiri (bukan title bawaan bslib) supaya posisinya bisa dikunci pasti.
tags$header(id = "app-navbar",
  div(class="brand-lockup",
      tags$img(src = "logo.svg", class = "brand-logo", alt = "Logo TitikUsaha"),
      span(HTML("Titik<strong>Usaha</strong>")))),
page_sidebar(
  window_title = "TitikUsaha | Cek lokasi usaha di Bandung",
  theme = theme_app,
  fillable = FALSE,  # FALSE agar kartu tidak terpotong dan halaman bisa di-scroll
  sidebar = sidebar(
    width = 265,
    open = "desktop",
    div(class="sidebar-caption", "Menu"),
    radioButtons("page", NULL,
      choiceNames = list(
        tagList(icon("house"), "Beranda"),
        tagList(icon("location-dot"), "Cek Lokasi"),
        tagList(icon("code-compare"), "Bandingkan"),
        tagList(icon("book-open"), "Panduan"),
        tagList(icon("circle-info"), "Tentang")
      ),
      choiceValues = c("home", "analysis", "comparison", "guide", "about"),
      selected = "home"
    ),
    uiOutput("user_box"),
    div(class="sidebar-foot",
        div(class="status-dot"),
        span("Data dari sumber publik"),
        tags$small("Khusus Kota Bandung"))
  ),
  uiOutput("page_content")
)))

# Peta dasar: OpenStreetMap standar (nama jalan, tempat, dan bangunan jelas,
# tanpa API key). Pengguna bisa pindah ke peta abu-abu polos lewat tombol layer.
base_map <- function() {
  leaflet(options = leafletOptions(minZoom = 11, maxZoom = 19)) %>%
    addProviderTiles("OpenStreetMap.Mapnik", group = "Peta jalan") %>%
    addProviderTiles("Esri.WorldGrayCanvas", group = "Abu-abu polos") %>%
    addLayersControl(baseGroups = c("Peta jalan", "Abu-abu polos"),
                     options = layersControlOptions(collapsed = TRUE))
}

dt_id <- list(
  search = "Cari:", lengthMenu = "Tampilkan _MENU_ baris", info = "_START_ sampai _END_ dari _TOTAL_ baris",
  infoEmpty = "Belum ada data", zeroRecords = "Tidak ada hasil yang cocok",
  emptyTable = "Belum ada tempat yang terdata di kecamatan ini",
  paginate = list(previous = "Sebelumnya", `next` = "Berikutnya")
)

server <- function(input, output, session) {
  # ---- Akun: daftar, masuk, keluar ----------------------------------------
  user <- reactiveVal(NULL)
  login_error <- reactiveVal(NULL)
  reg_error <- reactiveVal(NULL)

  start_session <- function(u) {
    user(u); login_error(NULL); reg_error(NULL)
    session$sendCustomMessage("clearAuthForms", list())
    session$sendCustomMessage("authState", list(on = TRUE))
  }
  msg_ui <- function(x) if (is.null(x)) NULL else div(class = "auth-msg", role = "alert", x)
  output$login_msg <- renderUI(msg_ui(login_error()))
  output$reg_msg <- renderUI(msg_ui(reg_error()))

  observeEvent(input$do_login, {
    res <- tryCatch(auth_login(input$login_email, input$login_pw),
                    error = function(e) list(ok = FALSE, msg = "Maaf, belum bisa masuk saat ini. Coba lagi sebentar."))
    if (res$ok) start_session(res$user) else login_error(res$msg)
  })
  observeEvent(input$do_register, {
    res <- tryCatch(auth_register(input$reg_name, input$reg_email, input$reg_pw),
                    error = function(e) list(ok = FALSE, msg = "Maaf, akunmu belum bisa dibuat saat ini. Coba lagi sebentar."))
    if (res$ok) start_session(res$user) else reg_error(res$msg)
  })
  # Klik "Keluar" -> tampilkan konfirmasi dulu
  observeEvent(input$do_logout, {
    showModal(modalDialog(
      title = "Keluar dari TitikUsaha?",
      "Apakah kamu yakin ingin keluar? Hasil cek lokasi yang sedang tampil akan hilang dari layar.",
      footer = tagList(
        modalButton("Batal"),
        actionButton("confirm_logout", "Ya, keluar", class = "btn btn-logout-yes")
      ),
      easyClose = TRUE, size = "s"
    ))
  })
  observeEvent(input$confirm_logout, {
    removeModal()
    user(NULL)
    current_result(NULL)
    session$sendCustomMessage("authState", list(on = FALSE))
  })

  output$user_box <- renderUI({
    u <- user(); req(u)
    div(class = "user-box",
        div(class = "user-box-name", u$name),
        div(class = "user-box-mail", u$email),
        actionLink("do_logout", tagList(icon("right-from-bracket"), "Keluar"), class = "btn-logout"))
  })

  boundaries <- reactiveVal(NULL)
  boundary_status <- reactiveVal("Peta batas kecamatan dimuat otomatis saat kamu menekan tombol cek.")
  poi_cache <- new.env(parent = emptyenv())
  current_result <- reactiveVal(NULL)
  comparison_result <- reactiveVal(NULL)
  comparison_polys <- reactiveVal(NULL)
  comparison_ids <- reactiveVal(c("loc1", "loc2"))
  comparison_selection <- reactiveVal(list(loc1 = NULL, loc2 = NULL))

  # Keep form values when a page is re-rendered or the user navigates away.
  analysis_form <- reactiveValues(business_type = "", business_category = "Kuliner", district = NULL)
  comparison_form <- reactiveValues(type = "", category = "Kuliner")

  observeEvent(input$business_type, {
    analysis_form$business_type <- input$business_type
  }, ignoreNULL = TRUE)
  observeEvent(input$business_category, {
    analysis_form$business_category <- input$business_category
  }, ignoreNULL = TRUE)
  observeEvent(input$district, {
    analysis_form$district <- input$district
  }, ignoreNULL = TRUE)
  observeEvent(input$comparison_type, {
    comparison_form$type <- input$comparison_type
  }, ignoreNULL = TRUE)
  observeEvent(input$comparison_category, {
    comparison_form$category <- input$comparison_category
  }, ignoreNULL = TRUE)

  # Capture all chosen comparison locations without causing the input UI to
  # re-render on every keystroke/selection.
  observe({
    ids <- comparison_ids()
    saved <- isolate(comparison_selection())
    for (id in ids) {
      value <- input[[paste0("district_", id)]]
      if (!is.null(value)) saved[[id]] <- value
    }
    comparison_selection(saved)
  })

  load_boundaries <- function() {
    boundary_status("Sedang memuat peta batas kecamatan...")
    tryCatch({
      b <- get_bandung_boundaries()
      boundaries(b)
      src <- attr(b, "boundary_source")
      if (is.null(src)) src <- "BIG"
      boundary_status(switch(src,
        BIG = paste0("Peta batas siap untuk ", nrow(b), " kecamatan (sumber: BIG)."),
        cache = paste0("Peta batas siap untuk ", nrow(b), " kecamatan (BIG sedang sulit dihubungi, memakai salinan tersimpan)."),
        lokal = paste0("Peta batas siap untuk ", nrow(b), " kecamatan (BIG sedang tidak bisa dihubungi, memakai data cadangan di aplikasi; batasnya perkiraan)."),
        paste0("Peta batas siap untuk ", nrow(b), " kecamatan.")
      ))
      TRUE
    }, error = function(e) {
      message("[boundaries] ", conditionMessage(e))
      boundary_status(paste0("Peta batas kecamatan belum bisa dimuat. ", conditionMessage(e)))
      FALSE
    })
  }

  observeEvent(input$page, {
    # Keep the form immediately responsive. District options are local; BIG
    # geometry is requested only on explicit retry or when analysis runs.
    if (input$page %in% c("analysis", "comparison") && is.null(boundaries())) {
      boundary_status("Peta batas kecamatan dimuat otomatis saat kamu menekan tombol cek.")
    }
    session$sendCustomMessage("scrollTop", list())
  }, ignoreInit = TRUE)

  observeEvent(input$retry_boundaries, {
    load_boundaries()
  }, ignoreInit = TRUE)

  observeEvent(input$go_analysis, {
    updateRadioButtons(session, "page", selected = "analysis")
  })
  observeEvent(input$go_about, {
    updateRadioButtons(session, "page", selected = "about")
  })
  observeEvent(input$go_guide, {
    updateRadioButtons(session, "page", selected = "guide")
  })

  output$page_content <- renderUI({
    page <- if (is.null(input$page)) "home" else input$page
    div(class = "page-stack", switch(page,
      home = home_ui(),
      analysis = analysis_ui(boundary_status(), boundaries(), isolate(reactiveValuesToList(analysis_form))),
      comparison = comparison_ui(
        boundary_status(), boundaries(), comparison_ids(),
        values = list(
          type = isolate(comparison_form$type),
          category = isolate(comparison_form$category),
          locations = isolate(comparison_selection())
        )
      ),
      guide = panduan_ui(),
      about = about_ui(),
      home_ui()
    ))
  })

  # Keep the comparison dropdowns searchable and prevent duplicate districts.
  observe({
    ids <- comparison_ids()
    choices_all <- district_options(boundaries())
    selected_values <- lapply(ids, function(id) input[[paste0("district_", id)]])
    names(selected_values) <- ids
    for (id in ids) {
      current <- selected_values[[id]]
      others <- unlist(selected_values[setdiff(ids, id)], use.names = FALSE)
      others <- others[!is.na(others) & nzchar(others)]
      has_current <- !is.null(current) && length(current) > 0 && nzchar(as.character(current[[1]]))
      current_value <- NULL
      if (has_current) {
        current_index <- match(normalize_name(current[[1]]), normalize_name(choices_all))
        if (!is.na(current_index)) current_value <- choices_all[[current_index]]
      }
      other_keys <- normalize_name(others)
      choices <- choices_all[!normalize_name(choices_all) %in% other_keys]
      if (!is.null(current_value) && !current_value %in% choices) choices <- c(current_value, choices)
      updateSelectizeInput(
        session, paste0("district_", id),
        choices = c("Pilih kecamatan" = "", choices),
        selected = if (is.null(current_value)) "" else current_value,
        server = FALSE
      )
    }
  })

  output$umkm_trend <- renderPlotly({
    d <- read_umkm_total()
    gg <- ggplot(d, aes(x=factor(tahun), y=jumlah_umkm, group=1)) +
      geom_area(fill="#DDF45B", alpha=.55) +
      geom_line(color="#214E3D", linewidth=1.4) +
      geom_point(shape=21, fill="#F59A2B", color="#171B18", size=4, stroke=1.3) +
      geom_text(aes(label=fmt_id(jumlah_umkm)), vjust=-1.2, size=4, fontface="bold") +
      scale_y_continuous(labels=label_number(big.mark=".", decimal.mark=","), expand=expansion(mult=c(.05,.22))) +
      labs(x=NULL, y="Jumlah usaha mikro", caption="Sumber: Open Data Kota Bandung / SIRKUIT") +
      theme_minimal(base_size=12) +
      theme(panel.grid.minor=element_blank(), plot.caption=element_text(color="#5B685F"))
    ggplotly(gg, tooltip=c("x","y")) %>% layout(margin=list(l=10,r=10,t=10,b=35)) %>% style_plotly()
  })

  observeEvent(input$run_analysis, {
    business_type <- if (is.null(input$business_type)) "" else stringr::str_trim(input$business_type)
    business_category <- if (is.null(input$business_category)) "" else input$business_category
    district <- if (is.null(input$district)) "" else input$district

    if (!nzchar(business_type)) {
      showNotification("Tulis dulu usaha yang mau kamu buka, ya.", type = "warning")
      return()
    }
    if (!nzchar(business_category)) {
      showNotification("Pilih dulu kategori usahamu, ya.", type = "warning")
      return()
    }
    if (!nzchar(district)) {
      showNotification("Pilih dulu kecamatannya. Kamu bisa mengetik namanya untuk mencari.", type = "warning")
      return()
    }
    tryCatch({
      res <- withProgress(message = "Sedang mengecek lokasimu", value = 0, {
        # Progress langsung muncul begitu tombol ditekan, termasuk saat peta dimuat.
        setProgress(0.04, detail = "Memulai pengecekan...")
        if (is.null(boundaries())) {
          setProgress(0.08, detail = "Memuat peta batas kecamatan (1 dari 4)...")
          if (!load_boundaries()) stop(sub("^Peta batas kecamatan belum bisa dimuat\\. ", "Peta batas kecamatan belum bisa dimuat: ", boundary_status()))
        }
        setProgress(0.25, detail = "Menyiapkan wilayah kecamatan (2 dari 4)...")
        b <- boundaries()
        poly <- b %>% filter(name_key == normalize_name(district))
        if (nrow(poly) == 0) stop("Peta batas kecamatan ini belum ditemukan. Coba muat ulang peta batas.")

        setProgress(0.35, detail = "Mencari usaha dan tempat ramai di sekitar (3 dari 4). Bagian ini paling lama, mohon ditunggu...")
        pois <- get_pois_combined(poly, business_type, business_category, poi_cache)
        setProgress(0.85, detail = "Menghitung dan merangkum hasilnya (4 dari 4)...")
        pop <- read_population() %>% filter(normalize_name(kecamatan) == normalize_name(district))
        area_km2 <- as.numeric(st_area(st_transform(poly, 32748))) / 1e6
        pop_n <- if (nrow(pop)) pop$jumlah_penduduk[1] else NA_real_
        direct <- pois %>% filter(match_type == "Pesaing teridentifikasi (kecocokan jenis)")
        related <- pois %>% filter(match_type == "Usaha sejenis/kategori terkait")
        support <- pois %>% filter(match_type == "Fasilitas pendukung")
        bm <- benchmark_percentiles(pop_n, ifelse(is.finite(pop_n), pop_n / area_km2, NA_real_), b)
        setProgress(1, detail = "Selesai")
        list(
          pop_pct = bm$pop_pct, dens_pct = bm$dens_pct,
          district = district, business = business_type, category = business_category,
          population = pop_n, area = area_km2,
          density = ifelse(is.finite(pop_n), pop_n / area_km2, NA_real_),
          pois = pois, direct = direct, related = related, support = support, checked = Sys.time()
        )
      })
      current_result(res)
      showNotification("Selesai! Gulir ke bawah untuk melihat hasilnya.", type = "message")
    }, error = function(e) {
      showNotification(paste0("Maaf, pengecekan belum berhasil. ", friendly_error(conditionMessage(e))), type = "error", duration = 15)
    })
  })

  output$analysis_results <- renderUI({
    r <- current_result()
    if (is.null(r)) return(empty_state("location-dot", "Hasilnya akan muncul di sini",
                                       "Isi rencana usahamu di atas, lalu tekan tombol “Cek potensi lokasi”."))
    n_direct <- nrow(r$direct); n_related <- nrow(r$related); n_support <- nrow(r$support)
    pop_ok <- is.finite(r$population); dens_ok <- is.finite(r$density)

    tagList(
      div(class="result-heading",
        div(h2(paste("Kecamatan", r$district)),
            div(class="chip-row-inline",
                span(class="chip chip-lime", icon("store"), r$business),
                span(class="chip chip-lav", icon("tag"), r$category))),
        actionButton("edit_analysis", "Ubah rencana", icon = icon("pen"), class="btn btn-outline-dark btn-sm")),

      {
        v <- assess_potential(r)
        div(class = paste0("summary-banner sb-", v$level),
          div(class = "summary-icon", icon("circle-check")),
          div(h4("Kesimpulan awal: ", v$headline),
            p(v$summary),
            tags$ul(class = "summary-list", lapply(v$reasons, function(x)
              tags$li(strong(c("-1" = "Kurang mendukung: ", "0" = "Netral: ", "1" = "Mendukung: ")[[as.character(x$sign)]]), x$text))),
            p(class = "small-note", v$note)))
      },

      div(class="summary-banner",
        div(class="summary-icon", icon("lightbulb")),
        div(h4("Gambaran singkat"),
          p(if (pop_ok) tagList("Di Kecamatan ", strong(r$district), " tinggal sekitar ", strong(fmt_id(r$population)), " orang",
                                if (dens_ok) tagList(" (", strong(fmt_id(round(r$density))), " orang per km²)"), ". ")
            else tagList("Data penduduk Kecamatan ", strong(r$district), " belum tersedia. "),
            "Di peta terdata ", strong(n_direct), " usaha yang mirip dengan ", strong(r$business),
            " dan ", strong(n_support), " tempat ramai atau fasilitas umum di sekitarnya. ",
            "Ini baru gambaran awal, ya. Datangi lokasinya sebelum memutuskan."))),

      div(class = "metric-grid",
        value_card("Jumlah penduduk", if (pop_ok) fmt_id(r$population) else "Belum tersedia",
          "Orang yang tinggal di kecamatan ini (data Semester II 2024). Belum tentu semuanya calon pembelimu.", "sage", "users"),
        value_card("Kepadatan", if (dens_ok) fmt_id(round(r$density)) else "Belum tersedia",
          "Orang per km². Makin besar angkanya, makin padat wilayahnya.", "lavender", "people-group"),
        value_card("Usaha serupa", fmt_id(n_direct),
          paste0("Tempat di peta yang nama atau jenisnya cocok dengan “", r$business, "”."), "yellow", "store"),
        value_card("Tempat ramai", fmt_id(n_support),
          "Pasar, sekolah, kampus, bank, rumah sakit, terminal, parkir, taman, dan sejenisnya.", "orange", "building")
      ),

      card(class="panel-card", card_header("Peta usaha dan tempat ramai"),
           leafletOutput("analysis_map", height="440px"),
           div(class="map-note", "Peta dasar © OpenStreetMap. Titik-titik berasal dari OpenStreetMap, jadi belum tentu mencakup semua usaha di lapangan.")),

      div(class = "analysis-lower-grid",
        card(class = "panel-card", card_header("Daftar tempat yang terdata"),
          DTOutput("poi_table")),
        card(class = "panel-card", card_header("Usaha mikro di seluruh Kota Bandung"),
          plotlyOutput("umkm_category_chart", height = "300px"),
          p(class = "small-note", "Angka ini untuk seluruh Kota Bandung (2022), bukan per kecamatan. Data kategori 2023 tidak ditampilkan karena belum lengkap: hanya mencakup empat kategori dan jumlahnya tidak sama dengan total kota."))
      ),

      card(class="panel-card", card_header("Cara membaca hasil ini"),
           uiOutput("analysis_interpretation"),
           accordion(open = FALSE, accordion_panel("Dari mana datanya, dan apa batasannya?",
             tags$ul(
               tags$li("Jumlah penduduk: Profil Perkembangan Kependudukan Kota Bandung 2025. Angka per kecamatan berasal dari data kependudukan Semester II 2024."),
               tags$li("Batas kecamatan: Badan Informasi Geospasial (BIG), edisi Juni 2026."),
               tags$li("Usaha dan tempat ramai: OpenStreetMap, peta terbuka yang diisi relawan. Hasilnya disimpan di komputermu selama 24 jam. Usaha yang belum dipetakan tidak akan muncul."),
               tags$li("Usaha mikro per kategori: Open Data Kota Bandung, tingkat kota. Hanya tahun 2022 yang ditampilkan karena data 2023 belum lengkap.")
             )
           ))
      ),
      div(class="action-row",
          downloadButton("download_report", "Unduh ringkasan (PDF)", class="btn btn-primary"))
    )
  })

  output$analysis_map <- renderLeaflet({
    r <- current_result()
    if(is.null(r)) return(base_map())
    poly <- boundaries() %>% filter(name_key==normalize_name(r$district))
    m <- base_map() %>%
      addPolygons(data=poly, color="#214E3D", weight=3, fillColor="#214E3D", fillOpacity=.08,
                  popup=~name)
    # Data Google Maps tanpa koordinat dihitung, tetapi tidak digambar di peta.
    map_pois <- r$pois
    if ("has_coord" %in% names(map_pois)) map_pois <- map_pois %>% filter(has_coord)
    if(nrow(map_pois)>0) {
      direct <- map_pois %>% filter(match_type=="Pesaing teridentifikasi (kecocokan jenis)")
      support <- map_pois %>% filter(match_type=="Fasilitas pendukung")
      if(nrow(direct)>0) m <- m %>% addCircleMarkers(data=direct, radius=6, color="#A34D3F",
             fillOpacity=.85, popup=~paste0("<b>",name,"</b><br>",detail))
      related <- map_pois %>% filter(match_type=="Usaha sejenis/kategori terkait")
      if(nrow(related)>0) m <- m %>% addCircleMarkers(data=related, radius=5, color="#D49A36", popup=~paste0("<b>",name,"</b><br>",detail))
      if(nrow(support)>0) m <- m %>% addCircleMarkers(data=support, radius=5, color="#6E63A5",
             fillOpacity=.8, popup=~paste0("<b>",name,"</b><br>",detail))
    }
    m %>% addLegend(position = "bottomright", opacity = 1,
                    colors = c("#A34D3F", "#D49A36", "#6E63A5"),
                    labels = c("Usaha serupa", "Usaha sekategori", "Tempat ramai & fasilitas")) %>%
      fitBounds(st_bbox(poly)[["xmin"]],st_bbox(poly)[["ymin"]],
                    st_bbox(poly)[["xmax"]],st_bbox(poly)[["ymax"]])
  })

  output$poi_table <- renderDT({
    r <- current_result(); req(r)
    d <- r$pois %>% st_drop_geometry() %>%
      mutate(Kelompok = unname(match_labels[match_type])) %>%
      select(Nama = name, Keterangan = detail, Kelompok)
    datatable(d, rownames=FALSE, options=list(pageLength=6, scrollX=TRUE, language = dt_id))
  })

  output$umkm_category_chart <- renderPlotly({
    d <- read_umkm_category()
    gg <- ggplot(d, aes(x=reorder(jenis_usaha,jumlah), y=jumlah, fill=jenis_usaha)) +
      geom_col(show.legend=FALSE) + coord_flip() +
      facet_wrap(~tahun, nrow=1) +
      scale_y_continuous(labels=label_number(big.mark=".", decimal.mark=",")) +
      scale_fill_manual(values=c("#214E3D","#A9BFA8","#DCD5F2","#F5E7A8","#9BB9C6","#C9A99E")) +
      labs(x=NULL,y="Jumlah usaha") + theme_minimal(base_size=12) +
      theme(panel.grid.minor=element_blank(),strip.text=element_text(face="bold"))
    ggplotly(gg) %>% style_plotly()
  })

  output$analysis_interpretation <- renderUI({
    r <- current_result(); req(r)
    n_direct <- nrow(r$direct); n_related <- nrow(r$related)
    steps <- c("Datang ke lokasi di jam ramai dan jam sepi.",
               "Hitung kira-kira berapa orang yang lewat.",
               "Tanyakan harga sewa dan cek ketersediaan parkir.",
               "Lihat langsung usaha sejenis di sekitar, termasuk yang tidak ada di peta.",
               "Kenali siapa calon pembelimu dan apakah mereka ada di sekitar situ.")
    div(class = "rg-wrap",
      div(class = "rg-card rg-lime",
        h4(icon("users"), "Soal jumlah penduduk"),
        p(if (is.finite(r$population))
            tagList("Ada sekitar ", strong(fmt_id(r$population)),
                    paste0(" penduduk di Kecamatan ", r$district, ". Angka ini menunjukkan seberapa ramai wilayahnya, bukan berapa orang yang pasti akan membeli dari usahamu."))
          else "Data penduduk untuk kecamatan ini belum tersedia."),
        if (is.finite(r$density)) p("Kepadatannya sekitar ", strong(fmt_id(round(r$density))), " orang per km\u00b2.")),
      div(class = "rg-card rg-butter",
        h4(icon("store"), "Soal usaha serupa"),
        p("Terdata ", strong(n_direct), " tempat yang mirip dengan usahamu, dan ", strong(n_related),
          " usaha lain di kategori yang sama. Angka ini hanya yang sudah ada di peta, bukan semua usaha yang buka."),
        if (n_direct == 0) p("Hasil 0 belum tentu berarti tanpa saingan. Bisa jadi usahanya belum dipetakan, jadi cek langsung di lapangan."),
        p(class = "rg-muted", "Kesimpulan di bagian atas memakai aturan sederhana dan hanya sebagai penyaringan awal, bukan jaminan.")),
      div(class = "rg-card rg-lav",
        h4(icon("clipboard-check"), "Langkah berikutnya"),
        p("Pakai hasil ini sebagai penyaringan awal. Sebelum menyewa tempat, coba:"),
        tags$ul(class = "rg-list", lapply(steps, tags$li)))
    )
  })

  observeEvent(input$edit_analysis, {
    current_result(NULL)
    updateTextInput(session,"business_type",value=if (is.null(input$business_type)) "" else input$business_type)
    updateSelectizeInput(session, "district", selected = input$district)
    session$sendCustomMessage("scrollTop", list())
  })

  observeEvent(input$add_location, {
    ids <- comparison_ids()
    if (length(ids) >= 6) {
      showNotification("Maksimal 6 kecamatan bisa dibandingkan sekaligus.", type = "warning")
      return()
    }
    saved <- isolate(comparison_selection())
    for (id in ids) {
      value <- input[[paste0("district_", id)]]
      if (!is.null(value)) saved[[id]] <- value
    }
    available_ids <- setdiff(paste0("loc", 3:6), ids)
    if (length(available_ids) == 0) {
      showNotification("Tidak ada slot kecamatan tambahan.", type = "warning")
      return()
    }
    next_id <- available_ids[[1]]
    saved[[next_id]] <- NULL
    comparison_selection(saved)
    comparison_ids(c(ids, next_id))
  })

  output$comparison_inputs <- renderUI({
    ids <- comparison_ids()
    districts <- district_options(boundaries())
    saved <- isolate(comparison_selection())
    div(class = "locations-grid", lapply(seq_along(ids), function(i) {
      id <- ids[i]
      selected <- saved[[id]]
      if (is.null(selected) || length(selected) == 0 || !nzchar(as.character(selected[[1]]))) {
        selected <- NULL
      } else {
        selected_index <- match(normalize_name(selected[[1]]), normalize_name(districts))
        selected <- if (is.na(selected_index)) NULL else districts[[selected_index]]
      }
      div(class = "location-input",
        div(class = "location-card-top",
          div(class = "location-label", paste("Kecamatan", i)),
          if (i > 2) actionButton(paste0("remove_", id), "Hapus", class = "btn btn-sm btn-outline-danger")
        ),
        searchable_district_input(
          paste0("district_", id), "Pilih kecamatan", districts, selected,
          placeholder = "Ketik nama kecamatan..."
        )
      )
    }))
  })

  lapply(paste0("loc", 3:6), function(id) {
    observeEvent(input[[paste0("remove_", id)]], {
      ids <- comparison_ids()
      saved <- isolate(comparison_selection())
      for (existing_id in ids) {
        value <- input[[paste0("district_", existing_id)]]
        if (!is.null(value)) saved[[existing_id]] <- value
      }
      saved[[id]] <- NULL
      comparison_selection(saved)
      comparison_ids(setdiff(ids, id))
    }, ignoreInit = TRUE)
  })

  observeEvent(input$run_comparison, {
    comparison_type <- if (is.null(input$comparison_type)) "" else stringr::str_trim(input$comparison_type)
    comparison_category <- if (is.null(input$comparison_category)) "" else input$comparison_category
    if (!nzchar(comparison_type)) {
      showNotification("Tulis dulu usaha yang mau dibandingkan, ya.", type = "warning")
      return()
    }
    if (!nzchar(comparison_category)) {
      showNotification("Pilih dulu kategori usahanya, ya.", type = "warning")
      return()
    }

    ids <- comparison_ids()
    raw_selected <- vapply(ids, function(id) {
      value <- input[[paste0("district_", id)]]
      if (is.null(value)) "" else as.character(value)
    }, character(1))
    selected_locations <- raw_selected[nzchar(raw_selected)]
    if (length(selected_locations) < 2) {
      showNotification("Pilih minimal dua kecamatan dulu. Kecamatan tambahan boleh dikosongkan.", type = "warning")
      return()
    }
    if (anyDuplicated(normalize_name(selected_locations))) {
      showNotification("Ada kecamatan yang terpilih dua kali. Pilih kecamatan yang berbeda, ya.", type = "warning")
      return()
    }
    tryCatch({
      out <- withProgress(message = "Sedang membandingkan kecamatan", value = 0, {
        setProgress(0.03, detail = "Memulai perbandingan...")
        if (is.null(boundaries())) {
          setProgress(0.06, detail = "Memuat peta batas kecamatan...")
          if (!load_boundaries()) stop(sub("^Peta batas kecamatan belum bisa dimuat\\. ", "Peta batas kecamatan belum bisa dimuat: ", boundary_status()))
        }
        b <- boundaries()
        n_loc <- length(selected_locations)
        lapply(seq_along(selected_locations), function(index) {
        nm <- selected_locations[[index]]
        setProgress(0.1 + 0.88 * (index - 1) / n_loc,
          detail = paste0("Mengecek ", nm, " (", index, " dari ", n_loc, "). Mohon ditunggu..."))
        poly <- b %>% filter(name_key == normalize_name(nm))
        if (nrow(poly) == 0) stop(paste("Peta batas belum ditemukan untuk", nm))
        pois <- get_pois_combined(poly, comparison_type, comparison_category, poi_cache)
        pop <- read_population() %>% filter(normalize_name(kecamatan) == normalize_name(nm))
        area <- as.numeric(st_area(st_transform(poly, 32748))) / 1e6
        population <- if (nrow(pop)) pop$jumlah_penduduk[1] else NA_real_
        data.frame(
          Kecamatan = nm,
          Penduduk = population,
          Luas_km2 = area,
          Kepadatan = if (is.finite(population) && is.finite(area) && area > 0) population / area else NA_real_,
          Pesaing_cocok_OSM = sum(pois$match_type == "Pesaing teridentifikasi (kecocokan jenis)"),
          Usaha_terkait_OSM = sum(pois$match_type == "Usaha sejenis/kategori terkait"),
          Fasilitas_OSM = sum(pois$match_type == "Fasilitas pendukung"),
          Objek_OSM = nrow(pois)
        )
        })
      })
      comparison_result(bind_rows(out))
      b <- boundaries()
      comparison_polys(bind_rows(lapply(selected_locations, function(nm) b %>% filter(name_key == normalize_name(nm)))))
      showNotification("Selesai! Gulir ke bawah untuk melihat perbandingannya.", type = "message")
    }, error = function(e) {
      showNotification(paste0("Maaf, perbandingan belum berhasil. ", friendly_error(conditionMessage(e))), type = "error", duration = 15)
    })
  })

  output$comparison_results <- renderUI({
    d <- comparison_result()
    if (is.null(d)) return(empty_state("code-compare", "Hasil perbandingan akan muncul di sini",
                                       "Pilih minimal dua kecamatan, lalu tekan “Bandingkan sekarang”."))
    facts <- list()
    if (any(is.finite(d$Penduduk))) {
      i <- which.max(d$Penduduk)
      facts <- c(facts, list(tags$li(strong("Penduduk terbanyak: "), d$Kecamatan[i], " (", fmt_id(d$Penduduk[i]), " orang)")))
    }
    if (any(is.finite(d$Kepadatan))) {
      i <- which.max(d$Kepadatan)
      facts <- c(facts, list(tags$li(strong("Paling padat: "), d$Kecamatan[i], " (", fmt_id(round(d$Kepadatan[i])), " orang per km²)")))
    }
    if (length(unique(d$Pesaing_cocok_OSM)) > 1) {
      i <- which.min(d$Pesaing_cocok_OSM)
      facts <- c(facts, list(tags$li(strong("Usaha serupa paling sedikit terdata: "), d$Kecamatan[i], " (", d$Pesaing_cocok_OSM[i], " tempat)")))
    } else {
      facts <- c(facts, list(tags$li("Jumlah usaha serupa yang terdata sama di semua kecamatan (", d$Pesaing_cocok_OSM[1], " tempat).")))
    }
    tagList(
      div(class="summary-banner",
        div(class="summary-icon", icon("lightbulb")),
        div(h4("Sekilas dari perbandingan"), tags$ul(class = "summary-list", facts))),
      div(class = "comparison-results-grid",
        card(class = "panel-card", card_header("Peta kecamatan yang dibandingkan"),
          leafletOutput("comparison_map", height = "390px")),
        card(class = "panel-card", card_header("Grafik perbandingan"),
          plotlyOutput("comparison_chart", height = "390px"))
      ),
      card(class = "panel-card", card_header("Tabel perbandingan"),
        DTOutput("comparison_table")),
      div(class = "insight-box yellow",
        h4("Cara membaca perbandingan ini"),
        p("Angka yang lebih besar tidak otomatis lebih baik. Penduduk banyak bisa berarti pasar luas, tetapi bisa juga berarti banyak saingan. Usaha serupa yang sedikit terdata juga bisa berarti belum banyak yang memetakan."),
        p("Gunakan ini untuk mempersempit pilihan, lalu survei langsung ke lokasi sebelum memutuskan."))
    )
  })
  output$comparison_map <- renderLeaflet({
    p <- comparison_polys()
    if(is.null(p)) return(base_map())
    m <- base_map()
    pal <- colorFactor(c("#C7D9C5","#DCD5F2","#F5E7A8","#BFD5DF","#E7C7BB","#B8C8B0"), domain=p$name)
    m <- m %>% addPolygons(data=p, color="#242923", weight=2, fillColor=~pal(name),
                           fillOpacity=.22, label=~name)
    bb <- st_bbox(p)
    m %>% fitBounds(bb[["xmin"]],bb[["ymin"]],bb[["xmax"]],bb[["ymax"]])
  })

  output$comparison_table <- renderDT({
    d <- comparison_result(); req(d)
    tbl <- d %>% mutate(across(where(is.numeric), ~round(.x, 2))) %>%
      rename(`Jumlah penduduk` = Penduduk, `Luas (km²)` = Luas_km2,
             `Kepadatan (orang/km²)` = Kepadatan, `Usaha serupa` = Pesaing_cocok_OSM,
             `Usaha sekategori` = Usaha_terkait_OSM, `Tempat ramai & fasilitas` = Fasilitas_OSM,
             `Total titik di peta` = Objek_OSM)
    datatable(tbl, rownames=FALSE, options=list(dom="t", scrollX=TRUE, language = dt_id))
  })
  output$comparison_chart <- renderPlotly({
    d <- comparison_result(); req(d)
    lab <- c(Penduduk = "Jumlah penduduk", Pesaing_cocok_OSM = "Usaha serupa",
             Usaha_terkait_OSM = "Usaha sekategori", Fasilitas_OSM = "Tempat ramai & fasilitas")
    long <- d %>% select(Kecamatan,Penduduk,Pesaing_cocok_OSM,Usaha_terkait_OSM,Fasilitas_OSM) %>%
      pivot_longer(-Kecamatan,names_to="Indikator",values_to="Nilai") %>%
      mutate(Indikator = factor(unname(lab[Indikator]), levels = unname(lab)))
    gg <- ggplot(long,aes(Kecamatan,Nilai,fill=Indikator)) +
      geom_col(color="#171B18", linewidth=.6, show.legend=FALSE) +
      facet_wrap(~Indikator,scales="free_y") +
      scale_fill_manual(values=setNames(c("#DDF45B","#F59A2B","#F8E9A1","#CFC7F4"), unname(lab))) +
      scale_y_continuous(labels=label_number(big.mark=".", decimal.mark=",")) +
      labs(x=NULL,y=NULL) + theme_minimal(base_size=11) +
      theme(legend.position="none",panel.grid.minor=element_blank(), axis.text.x=element_text(angle=35, hjust=1),
            strip.text=element_text(face="bold"))
    ggplotly(gg) %>% style_plotly()
  })

  output$download_report <- downloadHandler(
    filename = function() paste0("laporan-titikusaha-", gsub("[^a-z0-9]+", "-", tolower(current_result()$district)), ".pdf"),
    content = function(file) {
      r <- current_result(); req(r)
      build_report_pdf(r, file)
    }
  )

  # Bagian aplikasi baru tampil setelah masuk. Tanpa ini Shiny menunda output yang
  # awalnya tersembunyi dan isinya tidak muncul begitu pengguna selesai masuk.
  outputOptions(output, "page_content", suspendWhenHidden = FALSE)
  outputOptions(output, "user_box", suspendWhenHidden = FALSE)
  outputOptions(output, "login_msg", suspendWhenHidden = FALSE)
  outputOptions(output, "reg_msg", suspendWhenHidden = FALSE)
}

shinyApp(ui, server)
