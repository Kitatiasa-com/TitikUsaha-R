# Catatan validasi revisi V2

## Pemeriksaan data yang dapat direproduksi

| Pemeriksaan | Hasil |
|---|---|
| Jumlah kecamatan pada CSV penduduk | 30 |
| Nama kecamatan unik | 30 |
| Total penduduk pada CSV | 2.591.763 |
| Periode sumber penduduk | DKB Semester II 2024 |
| Total UMKM kota 2022 | 8.684 |
| Total UMKM kota 2023 | 9.686 |
| Total UMKM kota 2024 | 10.916 |
| Total UMKM kota 2025 | 12.124 |
| Jumlah kategori pada file 2022 | 6; total 8.684 |
| Jumlah kategori pada file 2023 | 4; total 7.195, tidak cocok dengan total kota 9.686 |

## Pemeriksaan implementasi

- Query OSM tidak lagi mewajibkan `name`; elemen tanpa nama dapat ikut bila memiliki tag yang dicari.
- Hasil query bbox dipotong lagi dengan poligon kecamatan.
- Elemen dideduplikasi berdasarkan tipe dan ID OSM.
- Kategori klasifikasi dipisah menjadi kecocokan jenis, usaha kategori terkait, fasilitas pendukung, dan objek lain.
- Cache disimpan lokal 24 jam.
- Luas dihitung dengan EPSG:32748.
- Data UMKM 2023 parsial tidak disertakan pada grafik distribusi.

## Batas validasi

Lingkungan pembuat arsip tidak menyediakan executable R/Rscript/RStudio. Karena itu, skrip `tests/validate_data.R` disediakan untuk dijalankan di RStudio, tetapi aplikasi belum dapat diklaim lulus uji runtime Shiny. Integrasi BIG, Overpass, dan tile peta bergantung pada ketersediaan layanan eksternal. Pengguna perlu menjalankan uji runtime pada komputer dengan R dan koneksi internet.
