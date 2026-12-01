# Seniora

Web app pendampingan lansia: pesan pendamping, konfirmasi pesanan, dashboard keluarga, dan tombol SOS.

Semuanya ada di satu file `index.html` (HTML + CSS + JavaScript, tanpa build). Buka langsung di browser, atau aktifkan **GitHub Pages** (Settings → Pages → Deploy from branch → `main` / root).

## Halaman
- `#beranda` – landing page
- `#pesan` – pilih layanan, tanggal, jam, durasi, dan pendamping
- `#konfirmasi` – ringkasan dan rincian biaya pesanan
- `#dashboard` – catat kondisi harian, grafik 7 hari, jadwal obat, riwayat SOS
- `#sos` – tombol SOS dengan hitung mundur 5 detik dan kontak darurat

## Catatan
- Semua nama, nomor telepon, alamat, harga, dan angka kesehatan adalah **data contoh**. Ubah di bagian `// ---- data` pada script.
- Tombol SOS masih **simulasi**: tidak ada pesan yang benar-benar dikirim. Butuh backend (misalnya layanan WhatsApp/SMS) untuk versi sungguhan.
- Data yang diisi (catatan, pesanan, kontak baru) belum disimpan dan hilang saat halaman dimuat ulang.
