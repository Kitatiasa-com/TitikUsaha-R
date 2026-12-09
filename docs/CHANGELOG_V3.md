# Perubahan V3

- Menu jadi 5: Beranda, Cek Lokasi, Bandingkan, Panduan, Tentang. Panduan berisi cara baca hasil, istilah, FAQ. Tentang berisi tujuan, sumber data, tim pembuat.
- Progress bar muncul di tengah atas begitu tombol ditekan, termasuk saat peta batas kecamatan dimuat (4 tahap di Cek Lokasi, per kecamatan di Bandingkan).
- Pengambilan peta batas BIG tidak lagi memakai req_get_url() (hanya ada di httr2 baru). Pesan error dibuat ramah dan ada tombol muat ulang.
- Judul halaman tidak miring; stiker dihapus. Hero dan kartu langkah lebih ringkas.
- Jarak antar kartu konsisten (24px) di semua halaman.
- Logika analisis (luas, kepadatan, klasifikasi OSM, cache) tidak diubah.

Catatan: diuji di R 4.3 dengan data tiruan untuk alur analisis dan perbandingan, serta validate_data.R dan validate_ui.R. Pengambilan data langsung dari BIG/Overpass dan tampilan peta Leaflet belum bisa diuji di lingkungan pembuat.
