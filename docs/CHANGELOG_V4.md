# Perubahan V4

- Peta batas kecamatan: BIG (timeout 20 detik) -> salinan tersimpan 30 hari -> file cadangan data/raw/bandung_kecamatan_cadangan.geojson (gabungan batas kelurahan, non-resmi, perkiraan).
- Pesan error peta menyebut penyebab sebenarnya dan dicatat di console dengan awalan [boundaries].
- Beranda: dashboard (sapaan, chip angka, kartu mulai, langkah berblob, kolom samping).
- Panduan: tidak diubah dari versi awal.
- Kartu bergaya outline tipis tanpa bayangan keras; latar titik dihapus. Radius menu sidebar tetap 14px.

Belum diuji runtime di R (lingkungan pembuat tidak punya R dan tidak bisa menjangkau BIG).
