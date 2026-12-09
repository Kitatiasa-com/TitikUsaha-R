# Laporan PDF satu halaman (A4) untuk satu kecamatan.
# Ditulis dengan paket grid bawaan R. Semua ukuran dalam inci, posisi y dihitung dari atas halaman.

pdf_clean <- function(x) {
  x <- enc2utf8(as.character(x))
  y <- suppressWarnings(iconv(x, "UTF-8", "ASCII//TRANSLIT"))
  bad <- is.na(y)
  y[bad] <- gsub("[^ -~]", "?", x[bad])
  gsub("[^ -~]", "", y)
}

id_date <- function(t) {
  bulan <- c("Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli",
             "Agustus", "September", "Oktober", "November", "Desember")
  paste(format(t, "%d"), bulan[as.integer(format(t, "%m"))], format(t, "%Y"))
}


# Logo TitikUsaha digambar dari path SVG (viewBox 48 x 48) memakai grid.
draw_logo <- function(x0, y0, size, H = 11.69) {
  k <- size / 48
  px <- function(v) grid::unit(x0 + v * k, "inches")
  py <- function(v) grid::unit(H - (y0 + v * k), "inches")
  lw <- function(w) w * k * 96
  ink <- "#171B18"; forest <- "#214E3D"
  bez <- function(p0, p1, p2, p3, n = 18) {
    t <- seq(0, 1, length.out = n)
    cbind((1 - t)^3 * p0[1] + 3 * (1 - t)^2 * t * p1[1] + 3 * (1 - t) * t^2 * p2[1] + t^3 * p3[1],
          (1 - t)^3 * p0[2] + 3 * (1 - t)^2 * t * p1[2] + 3 * (1 - t) * t^2 * p2[2] + t^3 * p3[2])
  }
  pin <- rbind(bez(c(24, 8.5), c(17.1, 8.5), c(12, 13.6), c(12, 20.1)),
               bez(c(12, 20.1), c(12, 28.5), c(24, 40), c(24, 40)),
               bez(c(24, 40), c(24, 40), c(36, 28.5), c(36, 20.1)),
               bez(c(36, 20.1), c(36, 13.6), c(30.9, 8.5), c(24, 8.5)))
  grid::grid.roundrect(x = px(2), y = py(2), width = grid::unit(44 * k, "inches"), height = grid::unit(44 * k, "inches"),
                       just = c("left", "top"), r = grid::unit(13 * k, "inches"),
                       gp = grid::gpar(fill = "#DDF45B", col = ink, lwd = lw(2.5)))
  grid::grid.polygon(x = px(pin[, 1]), y = py(pin[, 2]),
                     gp = grid::gpar(fill = forest, col = ink, lwd = lw(2), linejoin = "round"))
  grid::grid.polygon(x = px(c(17.5, 30.5, 29.1, 18.9)), y = py(c(17.2, 17.2, 13, 13)),
                     gp = grid::gpar(fill = "#F59A2B", col = ink, lwd = lw(1.6), linejoin = "round"))
  grid::grid.rect(x = px(19), y = py(17.8), width = grid::unit(10 * k, "inches"), height = grid::unit(7.2 * k, "inches"),
                  just = c("left", "top"), gp = grid::gpar(fill = "#FFFDF7", col = ink, lwd = lw(1.6)))
  grid::grid.rect(x = px(22.2), y = py(20.8), width = grid::unit(3.6 * k, "inches"), height = grid::unit(4.2 * k, "inches"),
                  just = c("left", "top"), gp = grid::gpar(fill = forest, col = NA))
}

build_report_pdf <- function(r, file) {
  W <- 8.27; H <- 11.69; M <- 0.6
  col <- list(forest = "#214E3D", lime = "#DDF45B", limeS = "#EEF8B8", lav = "#E9E4FA",
              butter = "#FCF3C8", orange = "#FFD9A0", ink = "#171B18", muted = "#5B685F",
              line = "#D8DAD2", paper = "#FAF8F1")

  grDevices::pdf(file, width = W, height = H, onefile = TRUE, title = paste("Laporan TitikUsaha -", r$district))
  on.exit(grDevices::dev.off(), add = TRUE)
  grid::grid.newpage()

  X <- function(v) grid::unit(v, "inches")
  Y <- function(v) grid::unit(H - v, "inches")

  txt <- function(x, y, label, size = 10, bold = FALSE, color = col$ink, just = "left") {
    grid::grid.text(pdf_clean(label), x = X(x), y = Y(y), just = c(just, "top"),
      gp = grid::gpar(fontsize = size, fontface = if (bold) "bold" else "plain", col = color))
  }
  box <- function(x, y, w, h, fill = "#FFFFFF", border = col$ink, lwd = 1, rad = 0.12) {
    grid::grid.roundrect(x = X(x), y = Y(y), width = X(w), height = X(h), just = c("left", "top"),
      r = grid::unit(rad, "inches"), gp = grid::gpar(fill = fill, col = border, lwd = lwd))
  }
  hline <- function(y, x1 = M, x2 = W - M, color = col$line) {
    grid::grid.lines(x = X(c(x1, x2)), y = Y(c(y, y)), gp = grid::gpar(col = color, lwd = 1))
  }
  para <- function(x, y, label, width = 92, size = 10, lh = 0.2, color = col$ink) {
    lines <- strwrap(pdf_clean(label), width = width)
    for (i in seq_along(lines)) txt(x, y + (i - 1) * lh, lines[i], size, color = color)
    y + length(lines) * lh
  }
  heading <- function(y, label) {
    txt(M, y, label, 13, TRUE)
    hline(y + 0.3)
    y + 0.45
  }
  num <- function(v, digits = 0) {
    if (is.null(v) || !is.finite(v)) return("Belum ada data")
    format(round(v, digits), big.mark = ".", decimal.mark = ",", nsmall = digits, scientific = FALSE, trim = TRUE)
  }

  n_direct  <- nrow(r$direct)
  n_related <- nrow(r$related)
  n_support <- nrow(r$support)
  pop_ok  <- is.finite(r$population)
  dens_ok <- is.finite(r$density)

  # ---- Kepala halaman -------------------------------------------------------
  grid::grid.rect(x = X(0), y = Y(0), width = X(W), height = X(1.3), just = c("left", "top"),
                  gp = grid::gpar(fill = col$forest, col = NA))
  draw_logo(M, 0.31, 0.68)
  txt(M + 0.82, 0.34, "TitikUsaha", 21, TRUE, "#FFFFFF")
  txt(M + 0.82, 0.76, "Laporan cek lokasi usaha di Bandung", 9.5, FALSE, col$lime)
  txt(W - M, 0.38, "Dibuat pada", 8, FALSE, "#BFD8C8", "right")
  txt(W - M, 0.57, id_date(r$checked), 10.5, TRUE, "#FFFFFF", "right")

  # ---- Judul ----------------------------------------------------------------
  txt(M, 1.55, "Kecamatan", 10, FALSE, col$muted)
  txt(M, 1.75, r$district, 27, TRUE)
  chip <- function(x, y, label, fill) {
    label <- pdf_clean(label)
    w <- nchar(label) * 0.068 + 0.34
    box(x, y, w, 0.31, fill, col$ink, 0.9, 0.15)
    txt(x + 0.17, y + 0.085, label, 9, TRUE)
    x + w + 0.12
  }
  nx <- chip(M, 2.35, paste("Usaha:", r$business), col$limeS)
  chip(nx, 2.35, paste("Kategori:", r$category), col$lav)

  # ---- Empat angka utama ----------------------------------------------------
  cw <- (W - 2 * M - 3 * 0.15) / 4
  cards <- list(
    list("Jumlah penduduk", if (pop_ok) num(r$population) else "Belum ada data", "orang tinggal di kecamatan ini", col$limeS),
    list("Kepadatan", if (dens_ok) num(r$density) else "Belum ada data", "orang per km\u00b2", col$lav),
    list("Usaha serupa", num(n_direct), "tempat di peta yang mirip usahamu", col$butter),
    list("Tempat ramai", num(n_support), "pasar, sekolah, kampus, bank, dan sejenisnya", col$orange)
  )
  for (i in seq_along(cards)) {
    cx0 <- M + (i - 1) * (cw + 0.15)
    box(cx0, 2.95, cw, 1.3, cards[[i]][[4]], col$ink, 1, 0.14)
    txt(cx0 + 0.16, 3.09, cards[[i]][[1]], 8.5, TRUE, col$ink)
    txt(cx0 + 0.16, 3.35, cards[[i]][[2]], if (nchar(cards[[i]][[2]]) > 9) 13 else 21, TRUE)
    para(cx0 + 0.16, 3.77, cards[[i]][[3]], width = 24, size = 7.5, lh = 0.14, color = col$muted)
  }

  # ---- Kesimpulan awal (menggantikan paragraf gambaran singkat; angkanya sudah di kartu) ----
  v <- assess_potential(r)
  y <- heading(4.6, paste0("Kesimpulan awal: ", v$headline))
  y <- para(M, y, v$summary, width = 104)
  for (rs in v$reasons) {
    mark <- c("-1" = "[-] ", "0" = "[=] ", "1" = "[+] ")[[as.character(rs$sign)]]
    y <- para(M + 0.1, y + 0.03, paste0(mark, rs$text), width = 112, size = 8, lh = 0.14)
  }
  y <- para(M, y + 0.06, "Aturan sederhana, bukan prediksi omzet. Data belum mencakup semua usaha, jadi datangi lokasinya sebelum memutuskan.", width = 120, size = 7.5, lh = 0.13, color = col$muted)

  # ---- Tabel tempat ---------------------------------------------------------
  y <- heading(y + 0.2, "Tempat yang terdata")
  pois <- if (inherits(r$pois, "sf")) sf::st_drop_geometry(r$pois) else as.data.frame(r$pois)
  keep <- c("Pesaing teridentifikasi (kecocokan jenis)", "Usaha sejenis/kategori terkait", "Fasilitas pendukung")
  pois <- pois[pois$match_type %in% keep, , drop = FALSE]
  pois <- pois[order(match(pois$match_type, keep)), , drop = FALSE]
  n_checks <- 5
  check_h <- 0.55 + n_checks * 0.235
  foot_top <- H - 0.95
  room <- foot_top - 0.2 - check_h - 0.25 - (y + 0.3)      # ruang untuk baris tabel
  max_rows <- max(3, min(8, floor((room - 0.3) / 0.27)))   # sisakan 0.3 untuk baris "dan N tempat lain"
  shown <- head(pois, if (nrow(pois) <= floor(room / 0.27) && nrow(pois) <= 8) nrow(pois) else max_rows)

  cx <- c(M + 0.12, M + 3.2, M + 5.35)
  box(M, y, W - 2 * M, 0.3, col$paper, col$line, 0.9, 0.06)
  txt(cx[1], y + 0.085, "Nama", 8.5, TRUE)
  txt(cx[2], y + 0.085, "Jenis", 8.5, TRUE)
  txt(cx[3], y + 0.085, "Kelompok", 8.5, TRUE)
  y <- y + 0.3
  if (nrow(shown) == 0) {
    txt(cx[1], y + 0.12, "Belum ada tempat yang terdata di kecamatan ini.", 9, FALSE, col$muted)
    y <- y + 0.45
  } else {
    for (i in seq_len(nrow(shown))) {
      nm <- pdf_clean(shown$name[i]); if (nchar(nm) > 44) nm <- paste0(substr(nm, 1, 41), "...")
      dt <- pdf_clean(gsub(" \u00b7 ", ", ", enc2utf8(as.character(shown$detail[i])), fixed = TRUE)); if (nchar(dt) > 30) dt <- paste0(substr(dt, 1, 27), "...")
      lab <- unname(match_labels[shown$match_type[i]]); if (is.na(lab)) lab <- shown$match_type[i]
      if (i %% 2 == 0) grid::grid.rect(x = X(M), y = Y(y), width = X(W - 2 * M), height = X(0.27),
                                       just = c("left", "top"), gp = grid::gpar(fill = col$paper, col = NA))
      txt(cx[1], y + 0.075, nm, 8.5)
      txt(cx[2], y + 0.075, dt, 8.5, FALSE, col$muted)
      txt(cx[3], y + 0.075, lab, 8.5)
      y <- y + 0.27
    }
    hline(y)
    if (nrow(pois) > nrow(shown)) {
      txt(M + 0.12, y + 0.08, paste0("dan ", nrow(pois) - nrow(shown), " tempat lain. Daftar lengkap ada di aplikasi."), 8, FALSE, col$muted)
      y <- y + 0.3
    }
  }

  # ---- Sebelum menyewa tempat ----------------------------------------------
  y <- y + 0.25
  checks <- c("Datang ke lokasi di jam ramai dan jam sepi.",
              "Hitung kira-kira berapa orang yang lewat.",
              "Tanyakan harga sewa dan cek ketersediaan parkir.",
              "Lihat usaha sejenis di sekitar, termasuk yang tidak ada di peta.",
              "Kenali calon pembelimu dan apakah mereka ada di sekitar situ.")
  box(M, y, W - 2 * M, check_h, col$lav, col$ink, 1, 0.14)
  txt(M + 0.2, y + 0.16, "Sebelum menyewa tempat", 11.5, TRUE)
  for (i in seq_along(checks)) {
    yy <- y + 0.5 + (i - 1) * 0.235
    box(M + 0.22, yy + 0.01, 0.14, 0.14, "#FFFFFF", col$ink, 0.9, 0.03)
    txt(M + 0.48, yy, checks[i], 9.5)
  }

  # ---- Kaki halaman ---------------------------------------------------------
  fy <- H - 0.95
  hline(fy, color = col$ink)
  foot <- paste("Sumber: penduduk dari data kependudukan Semester II 2024 (Profil Perkembangan Kependudukan Kota Bandung 2025);",
                "batas wilayah dari BIG; usaha dan tempat ramai dari OpenStreetMap, peta terbuka yang diisi relawan dan tidak mencakup semua usaha.",
                "Laporan ini penyaringan awal, bukan ramalan omzet atau jaminan keberhasilan usaha.")
  para(M, fy + 0.12, foot, width = 130, size = 7.5, lh = 0.14, color = col$muted)
  txt(M, fy + 0.62, "TitikUsaha", 8.5, TRUE, col$forest)
  txt(W - M, fy + 0.62, "Halaman 1 dari 1", 8, FALSE, col$muted, "right")
  invisible(file)
}
