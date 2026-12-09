# Catatan Perbaikan UI dan Interaksi

## Arah desain dipertahankan

Aplikasi tetap menggunakan **Modern Neo-Brutalism + Data Intelligence Dashboard + Geospatial Intelligence**. Palet Forest Green, Sage, Lavender, Butter Yellow, Warm Cream, dan Ink tidak diganti. Perubahan berfokus pada layout, jarak antarkomponen, keterbacaan, responsivitas, dan perilaku input.

## Perubahan yang diterapkan

### 1. Navigasi dan layout
- Warna teks navigasi aktif dipaksa putih agar kontras dengan latar Forest Green.
- Sidebar terbuka pada desktop dan dapat diciutkan pada layar kecil.
- Padding konten utama, judul halaman, serta jarak antarbagian diseragamkan.
- Beranda menggunakan grid empat langkah yang berubah menjadi dua kolom dan satu kolom pada layar lebih kecil.

### 2. Form Analisis Lokasi
- Tiga input disusun dalam grid yang proporsional pada desktop dan ditumpuk pada mobile.
- Tinggi kontrol input dinaikkan dan label/hint diperjelas.
- Dropdown kecamatan menggunakan Selectize agar bisa diketik dan dicari.
- Pilihan 30 kecamatan diambil dari CSV penduduk lokal, sehingga daftar tetap muncul meskipun BIG sedang tidak dapat diakses.
- Status ketersediaan geometri BIG ditampilkan terpisah. Tombol muat ulang batas wilayah muncul ketika geometri belum tersedia.
- Validasi input memberi notifikasi spesifik ketika jenis usaha, kategori, atau kecamatan belum dipilih.

### 3. Form Perbandingan
- Input konteks usaha dikelompokkan menjadi dua kolom.
- Pemilihan kecamatan ditampilkan sebagai kartu dua kolom.
- Setiap dropdown dapat dicari.
- Pilihan kecamatan yang sudah dipakai dikeluarkan dari pilihan lokasi lain.
- Sistem memvalidasi lokasi kosong dan duplikat sebelum analisis dijalankan.
- Nilai pilihan dipertahankan ketika lokasi ditambah, dihapus, atau halaman dirender ulang.
- Jumlah lokasi dibatasi 2–6.

### 4. Hasil analisis
- Empat kartu metrik menggunakan grid empat kolom (dua kolom pada tablet dan satu kolom pada mobile).
- Tabel dan grafik ditata berdampingan pada layar lebar.
- Peta dan hasil perbandingan juga ditata berdampingan pada layar lebar.
- Dropdown tidak lagi terpotong oleh overflow card.

### 5. Batas wilayah BIG
- Pengambilan poligon memakai filter kota yang spesifik dan fallback query `LIKE`.
- Pemanggilan URL request BIG diperbaiki menggunakan getter URL `req_get_url()`; sebelumnya `req_url()` dipakai seperti getter padahal merupakan fungsi untuk mengubah URL.
- Nama kecamatan dibaca dari atribut `WADMKC`/atribut cadangan yang tersedia.
- Jika pengambilan BIG gagal, cache geometri lokal yang tervalidasi dan berumur maksimal 30 hari dapat dipakai.
- Cache geometri hanya dibuat setelah data berhasil diterima dan divalidasi.

### 6. Logika analisis yang dipertahankan
- Rumus luas dan kepadatan penduduk tidak diubah.
- Proses klasifikasi pesaing/fasilitas OSM tidak diubah.
- Definisi indikator, pembatasan data UMKM tingkat kota, dan keterangan keterbatasan data tetap dipertahankan.
- Tidak ada penambahan skor potensi atau klaim prediktif baru.

## Pemeriksaan yang disertakan

- `tests/validate_data.R`: validasi dataset yang sudah ada.
- `tests/validate_ui.R`: pemeriksaan jumlah pilihan kecamatan lokal dan pembentukan kontrol UI.

## Catatan runtime

Arsip ini belum dapat dijalankan di lingkungan pembuat karena executable R/Rscript/RStudio tidak tersedia. Karena itu, pemeriksaan runtime Shiny, render Selectize di browser, integrasi BIG/Overpass, dan unduhan PDF tetap perlu dijalankan di RStudio pada komputer pengguna. Ini bukan klaim bahwa seluruh API eksternal selalu tersedia.
