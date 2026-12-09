# Strategi Potensi Tempat UMKM — Revisi V2

Aplikasi R Shiny untuk membantu pengguna menyaring dan membandingkan kecamatan di Kota Bandung berdasarkan demografi, objek usaha yang teridentifikasi, serta fasilitas pendukung. Aplikasi ini adalah **alat bantu keputusan awal**, bukan prediktor keberhasilan usaha.

## V3
Lihat `CHANGELOG_V3.md`: menu Panduan dan Tentang dipisah, progress bar sejak tombol ditekan, jarak kartu dirapikan.

## Perbaikan pada V2 + penyempurnaan UI
- Arah desain Modern Neo-Brutalism + Data Intelligence + Geospatial Intelligence tetap dipertahankan.
- Tata letak form diperbaiki agar proporsional, memiliki jarak yang cukup, dan lebih ringkas pada desktop.
- Dropdown kecamatan dapat dicari dengan mengetik nama, dan 30 pilihan kecamatan dibaca dari CSV lokal agar tetap tersedia ketika layanan BIG sedang tidak bisa diakses.
- Form perbandingan mempertahankan pilihan ketika lokasi ditambah/dihapus dan mencegah kecamatan duplikat.
- Warna teks navigasi aktif diperbaiki agar kontras.
- Kartu metrik, grafik, tabel, dan peta ditata ulang untuk mengurangi scroll yang tidak perlu.
- Sidebar desktop dapat diciutkan pada layar kecil; layout form dan hasil menyesuaikan tablet/mobile.
- Batas wilayah BIG memiliki query fallback dan cache lokal maksimal 30 hari.

## Perbaikan pada V2
- Periode penduduk diperjelas: DKB Semester II 2024, dipublikasikan dalam Profil Perkembangan Kependudukan Kota Bandung 2025.
- Grafik kategori UMKM hanya menampilkan 2022 yang lengkap. Data kategori 2023 tetap disimpan tetapi ditandai parsial dan tidak dipakai sebagai komposisi lengkap.
- Pencarian OSM tidak lagi mewajibkan tag `name`; objek tanpa nama dengan tag relevan dapat terambil.
- Pencarian POI diperluas untuk toko, fasilitas, kantor, transportasi, dan rekreasi.
- Objek dipotong terhadap poligon kecamatan, dideduplikasi berdasarkan tipe dan ID OSM, serta diklasifikasikan sebagai kecocokan jenis, usaha kategori terkait, fasilitas pendukung, atau objek lain.
- Cache OSM disimpan lokal 24 jam agar tidak selalu meminta data baru ke Overpass.
- Metadata dan data dictionary ditambahkan.
- Luas dihitung dengan proyeksi UTM 48S (EPSG:32748).
- Tidak ada skor potensi, prediksi omzet, laba, atau pelanggan yang dibuat tanpa data valid.

## Persyaratan
- R versi 4.2 atau lebih baru direkomendasikan.
- RStudio Desktop.
- Koneksi internet saat memuat batas BIG dan POI OSM.

## Cara menjalankan di Windows
1. Ekstrak ZIP ke folder yang mudah ditemukan, misalnya `Documents/StrategiPotensiTempatUMKM`.
2. Buka RStudio.
3. Pilih **File → Open Project...**, lalu pilih `StrategiPotensiTempatUMKM.Rproj`.
4. Pada tab Console, jalankan:

```r
source("INSTALL_PACKAGES.R")
```

5. Setelah instalasi selesai, jalankan:

```r
shiny::runApp()
```

6. Browser akan terbuka. Masuk ke **Analisis Lokasi** atau **Perbandingan**. Daftar 30 kecamatan sudah tersedia dari CSV lokal dan dapat dicari. Poligon kecamatan dari BIG baru diminta ketika pengguna menjalankan analisis atau menekan tombol **Muat ulang batas wilayah**.

## Validasi data dan UI lokal
Dari root proyek jalankan:

```r
source("tests/validate_data.R")
source("tests/validate_ui.R")
```

Skrip memeriksa 30 kecamatan unik, periode DKB, angka total UMKM, dan mendeteksi data kategori 2023 yang parsial.

## Fitur
- Beranda dengan tren total UMKM Kota Bandung 2022–2025.
- Analisis satu kecamatan: input jenis usaha bebas, kategori, peta, penduduk, luas, kepadatan, objek OSM, tabel, interpretasi, dan PDF.
- Perbandingan 2–6 kecamatan untuk jenis usaha dan kategori yang sama.
- Halaman Tentang & Cara Kerja berisi sumber dan batasan.
- Cache lokal OSM 24 jam pada `data/cache/`.

## Sumber dan batasan data
Lihat `data/SUMBER_DATA.md` dan `data/metadata/data_dictionary.csv`.

Penting:
- Total UMKM hanya tersedia di tingkat kota; aplikasi tidak mengalokasikannya ke kecamatan.
- Jumlah penduduk bukan jumlah calon pelanggan.
- Data OSM bersifat crowdsourced dan tidak menjamin semua usaha aktif sudah terpetakan.
- Kecocokan jenis usaha adalah hasil pencarian berbasis nama/tag. Label tersebut bukan verifikasi lapangan.
- Kategori usaha terkait tidak otomatis berarti pesaing langsung.
- Untuk keputusan bisnis, verifikasi lokasi melalui survei lapangan, harga sewa, akses, arus orang, jam operasi, dan kondisi pesaing.

## Troubleshooting
- **Batas BIG gagal dimuat:** periksa koneksi internet, lalu tutup dan jalankan ulang aplikasi. Layanan eksternal dapat mengalami gangguan.
- **Overpass timeout/429:** tunggu beberapa menit dan jalankan ulang. Jika cache sudah tersedia, aplikasi menggunakannya selama 24 jam.
- **Paket R gagal dipasang:** jalankan `install.packages("nama_paket")` di Console dan perhatikan pesan error lengkap.
- **Peta tidak tampil:** pastikan koneksi internet mengizinkan akses tile peta.

## Catatan pengujian
Skrip validasi data dan UI disertakan. Lingkungan pembuat ZIP tidak memiliki executable R/Rscript/RStudio, sehingga aplikasi belum dapat diklaim lulus uji runtime Shiny. Jalankan kedua skrip validasi, kemudian uji alur input, pencarian kecamatan, tambah/hapus lokasi, peta BIG/OSM, dan unduhan PDF pada komputer pengguna. API eksternal dapat mengalami gangguan.
