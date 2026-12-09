# Tampilan sebelum masuk aplikasi: landing, form masuk, dan form daftar.
# Semuanya HTML statis di dalam satu elemen #gate. Perpindahan antar tampilan
# dilakukan di browser lewat atribut data-view (lihat www/gate.js), jadi cepat
# dan isi form tidak hilang saat pengguna berpindah antara Masuk dan Daftar.

gate_ui <- function() {
  go <- function(view, ..., class = "btn") {
    tags$button(type = "button", class = class, `data-go` = view, ...)
  }
  logo <- function(cls = "brand-lockup") {
    div(class = cls, tags$img(src = "logo.svg", class = "brand-logo", alt = ""), span(HTML("Titik<strong>Usaha</strong>")))
  }
  step <- function(n, ico, title, text) {
    div(class = "lp-step",
        div(class = "lp-step-top", span(class = "lp-step-num", n), div(class = "lp-step-ico", icon(ico))),
        h3(title), p(text))
  }

  div(id = "gate", `data-view` = "landing",

    # ---------------------------------------------------------------- Landing
    div(class = "view-landing",
      tags$header(class = "lp-nav",
        div(class = "lp-wrap lp-nav-in",
          logo(),
          div(class = "lp-nav-actions",
              go("login", "Masuk", class = "btn lp-btn-ghost"),
              go("register", "Daftar", class = "btn btn-primary lp-btn-sm")))),

      tags$section(class = "lp-hero",
        div(class = "lp-wrap lp-hero-in",
          div(class = "lp-hero-text",
            span(class = "lp-kicker", icon("location-dot"), "Khusus Kota Bandung"),
            h1("Cek dulu lokasi usahamu, sebelum menyewa tempat."),
            p(class = "lp-lead",
              "TitikUsaha menunjukkan berapa banyak penduduk, usaha serupa, dan tempat ramai di kecamatan pilihanmu. Singkat, pakai bahasa sehari-hari, dan berbasis data publik."),
            div(class = "lp-cta",
                go("register", "Mulai cek lokasi", icon("arrow-right"), class = "btn btn-primary btn-lg"),
                go("login", "Sudah punya akun? Masuk", class = "btn lp-link")),
            p(class = "lp-note", "Daftar cukup dengan nama, email, dan kata sandi.")),

          div(class = "lp-hero-art", `aria-hidden` = "true",
            div(class = "lp-mock",
              div(class = "lp-mock-tag", "Contoh tampilan"),
              div(class = "lp-mock-small", "Kecamatan"),
              div(class = "lp-mock-title", "Arcamanik"),
              div(class = "lp-mock-grid",
                div(class = "lp-mock-tile lp-t-lime", span(class = "lp-mock-num", "83.843"), span(class = "lp-mock-lab", "Jumlah penduduk")),
                div(class = "lp-mock-tile lp-t-lav", span(class = "lp-mock-num", "11.410"), span(class = "lp-mock-lab", "orang per km²"))),
              div(class = "lp-mock-note", icon("lightbulb"),
                  span(tags$strong("Hasil 0 belum tentu berarti tanpa saingan."), " Bisa jadi usahanya belum dipetakan."))))
        )),

      tags$section(class = "lp-section",
        div(class = "lp-wrap",
          div(class = "lp-head", h2("Cara kerjanya"), p("Tiga langkah, tidak sampai lima menit.")),
          div(class = "lp-steps",
            step(1, "pen", "Isi rencana usahamu", "Tulis jenis usaha, pilih kategori, lalu pilih kecamatan di Bandung."),
            step(2, "map-location-dot", "Lihat gambaran lokasinya", "Ada jumlah penduduk, usaha yang mirip, tempat ramai di sekitar, dan petanya."),
            step(3, "file-arrow-down", "Unduh ringkasan PDF", "Simpan hasilnya satu halaman untuk dibaca lagi atau dibawa survei.")))),

      tags$section(class = "lp-section lp-section-tight",
        div(class = "lp-wrap",
          div(class = "lp-trust",
            div(class = "lp-trust-text",
              h2("Pakai data publik, jujur soal batasnya"),
              p("Penduduk dari data kependudukan Kota Bandung, batas wilayah dari BIG, dan usaha serta tempat ramai dari OpenStreetMap. Peta itu diisi relawan, jadi tidak semua usaha ada di sana.")),
            div(class = "lp-trust-note", icon("circle-info"),
                span(tags$strong("Ini penyaringan awal."), " Bukan ramalan omzet dan bukan jaminan usahamu berhasil. Datangi lokasinya sebelum memutuskan."))))),

      tags$section(class = "lp-section",
        div(class = "lp-wrap",
          div(class = "lp-final",
            h2("Siap cek lokasi pertamamu?"),
            go("register", "Daftar dan mulai", icon("arrow-right"), class = "btn btn-primary btn-lg")))),

      tags$footer(class = "lp-foot", div(class = "lp-wrap lp-foot-in",
        logo("brand-lockup lp-foot-brand"),
        span(class = "lp-foot-text", "Khusus Kota Bandung. Data dari sumber publik.")))
    ),

    # ------------------------------------------------------- Masuk dan daftar
    div(class = "view-auth",
      div(class = "auth-wrap",
        go("landing", icon("arrow-left"), "Kembali ke beranda", class = "btn auth-back"),
        div(class = "auth-card",
          logo("brand-lockup auth-brand"),
          div(class = "auth-tabs", role = "tablist",
              go("login", "Masuk", class = "auth-tab tab-login"),
              go("register", "Daftar", class = "auth-tab tab-register")),

          div(class = "auth-form form-login",
            h2("Selamat datang kembali"),
            p(class = "auth-sub", "Masuk untuk mulai mengecek lokasi usahamu."),
            textInput("login_email", "Email", placeholder = "nama@email.com", width = "100%"),
            passwordInput("login_pw", "Kata sandi", width = "100%"),
            uiOutput("login_msg"),
            actionButton("do_login", "Masuk", class = "btn btn-primary btn-lg auth-submit"),
            p(class = "auth-switch", "Belum punya akun? ", go("register", "Daftar di sini", class = "auth-inline"))),

          div(class = "auth-form form-register",
            h2("Buat akun baru"),
            p(class = "auth-sub", "Cukup tiga isian. Tidak sampai satu menit."),
            textInput("reg_name", "Nama", placeholder = "Nama panggilanmu", width = "100%"),
            textInput("reg_email", "Email", placeholder = "nama@email.com", width = "100%"),
            passwordInput("reg_pw", "Kata sandi", placeholder = "Minimal 6 karakter", width = "100%"),
            uiOutput("reg_msg"),
            actionButton("do_register", "Daftar dan masuk", class = "btn btn-primary btn-lg auth-submit"),
            p(class = "auth-switch", "Sudah punya akun? ", go("login", "Masuk di sini", class = "auth-inline")))
        )))
  )
}
