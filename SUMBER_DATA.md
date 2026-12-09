# Sumber data dan keputusan kualitas

## 1. Penduduk per kecamatan
- File: `raw/penduduk_kecamatan_2025.csv`
- Sumber: Profil Perkembangan Kependudukan Kota Bandung 2025, tabel bersumber dari Data Konsolidasi Bersih (DKB) Semester II 2024.
- Label yang benar di aplikasi: **DKB Semester II 2024 (dipublikasikan dalam profil 2025)**.
- Tidak boleh disebut data penduduk hasil pengukuran tahun 2025.
- Tingkat spasial: kecamatan.

## 2. Total usaha mikro
- File: `raw/umkm_total_kota_bandung_2022_2025.csv`
- Sumber: Open Data Kota Bandung / SIRKUIT / Dinas Koperasi dan UKM.
- Tingkat spasial: Kota Bandung. Tidak boleh dibagi atau dialokasikan ke kecamatan.

## 3. UMKM menurut jenis usaha
- File: `raw/umkm_jenis_usaha_2022_2023.csv`
- Sumber: Open Data Kota Bandung.
- Tahun 2022: enam kategori pada file berjumlah 8.684 dan cocok dengan total kota.
- Tahun 2023: file hanya memiliki empat kategori dengan jumlah 7.195, sedangkan total kota 9.686. Karena selisih 2.491 belum terjelaskan, tahun 2023 ditandai parsial dan sengaja tidak ditampilkan sebagai komposisi lengkap.

## 4. Batas kecamatan
- Sumber live: BIG RBI, layer poligon kecamatan.
- Aplikasi mengambil poligon saat pengguna membuka Analisis Lokasi/Perbandingan.
- Luas dihitung setelah transformasi ke EPSG:32748 (UTM 48S), bukan dari derajat koordinat.

## 5. POI dan fasilitas
- Sumber live: OpenStreetMap melalui Overpass API.
- Query mencakup objek `shop`, `amenity`, `office`, `public_transport`, dan `leisure`; objek tanpa nama juga dapat diambil bila memiliki tag relevan.
- Objek dipotong kembali terhadap poligon kecamatan dan dideduplikasi dengan tipe serta ID OSM.
- Cache lokal 24 jam di `data/cache/`.
- Pencocokan pesaing menggabungkan kecocokan nama dan aturan tag terbatas untuk tipe usaha tertentu. Klasifikasi kategori terkait bukan bukti pesaing langsung.
- OSM bersifat crowdsourced; jumlah objek adalah jumlah yang teridentifikasi, bukan sensus seluruh usaha aktif.

## 6. Dataset UMKM Google Maps (lokal)
- File: `raw/umkm_gmaps_bandung.csv`, dibuat dari `Dataset_UMKM_Bandung_Revisi.xlsx` (sheet "Data UMKM"; sheet "Tambahan F&B GMaps" sudah termasuk di dalamnya).
- Isi: 323 usaha (coffee shop, food court, food and beverages, food store, laundry, beauty salon, barber shop).
- Pembersihan: 12 baris duplikat `place_id` dibuang (baris dengan koordinat dipertahankan), 1 baris tanpa nama usaha ("Bandung") dibuang, rating teks diubah menjadi angka, "Lihat Data Lengkap" pada jam buka dikosongkan.
- Kecamatan ditentukan dari alamat (bukan dari koordinat). 15 usaha beralamat di luar Kota Bandung atau tidak punya kecamatan yang dapat dikenali, sehingga tidak dihitung di kecamatan mana pun.
- 52 usaha tidak punya koordinat: tetap dihitung dan tampil di tabel, tetapi tidak digambar di peta.
- Dipakai bersama OSM. Jika nama usaha sama dengan objek OSM, yang dipakai versi OSM agar tidak terhitung dua kali.
- Ini bukan sensus: hanya usaha yang terkumpul pada dataset tersebut.

## Prinsip interpretasi
- Penduduk bukan jumlah calon pelanggan.
- POI OSM bukan data resmi jumlah UMKM.
- Tidak ada prediksi omzet, laba, jumlah pelanggan, atau jaminan keberhasilan.
- Tidak dibuat skor gabungan potensi tanpa data dan bobot yang tervalidasi.
