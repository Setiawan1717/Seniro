# Seniora

Web app pendampingan lansia: pesan pendamping, konfirmasi pesanan, dashboard keluarga, dan tombol SOS, dengan login dan database Supabase.

- `index.html` – seluruh aplikasi (HTML + CSS + JavaScript, tanpa build)
- `assets/` – logo dan foto
- `supabase/migrations/` – skema database, aturan akses (RLS), dan data awal

## Online di Vercel
1. Buka https://vercel.com/new, masuk dengan GitHub, lalu pilih repo **Seniro** → **Import**.
2. *Project Name*: `seniora`. *Framework Preset*: **Other**. Biarkan Build Command dan Output Directory kosong.
3. Klik **Deploy**. Alamatnya `https://seniora.vercel.app` (kalau nama itu sudah dipakai orang lain, Vercel memberi nama lain; bisa diganti di Settings → Domains).
4. Setiap push ke `main` otomatis memperbarui website.

## Halaman
| Alamat | Isi | Perlu login |
|---|---|---|
| `#beranda` | Landing page | Tidak |
| `#masuk` | Masuk, daftar, lupa password | – |
| `#pesan` | Pilih layanan, tanggal, jam, durasi, pendamping | Ya |
| `#konfirmasi` | Ringkasan dan rincian biaya pesanan | Ya |
| `#dashboard` | Profil orang tua, catatan kesehatan, grafik 7 hari, jadwal obat, anggota keluarga | Ya |
| `#sos` | Tombol SOS, kontak darurat, riwayat | Ya |

## Siapa bisa melihat apa
- **Keluarga**: hanya data orang tua yang ia buat atau yang ia diundangi. Anggota lain diundang lewat email (orangnya harus sudah daftar).
- **Pendamping**: akun yang ditautkan ke baris di tabel `pendamping` (kolom `user_id`). Ia bisa melihat dan mencatat kondisi lansia selama ada pesanan berstatus menunggu/dikonfirmasi.
- **Admin**: `peran = 'admin'` di tabel `profiles`. Bisa mengelola layanan dan pendamping.
- Harga, nomor pesanan, dan status awal dihitung di server, tidak bisa diubah dari browser.

## Pengaturan di dashboard Supabase (wajib sebelum dipakai)
1. **Authentication → URL Configuration**: isi *Site URL* dengan alamat website (misalnya `https://seniora.vercel.app`) dan tambahkan alamat yang sama di *Redirect URLs*. Tanpa ini, link konfirmasi email dan reset password mengarah ke `localhost`.
2. **Email**: layanan email bawaan Supabase hanya mengirim ke anggota tim project dan dibatasi beberapa email per jam. Untuk pengguna umum, pasang SMTP sendiri di **Authentication → Emails → SMTP Settings** (misalnya Resend, Brevo, atau Gmail SMTP). Untuk uji coba, bisa matikan **Confirm email** di **Authentication → Sign In / Providers → Email**.
3. **Jadikan akun Anda admin** (SQL Editor):
   ```sql
   update profiles set peran = 'admin' where id = (select id from auth.users where email = 'email-anda@contoh.com');
   ```
4. **Tautkan akun pendamping**:
   ```sql
   update profiles set peran = 'pendamping' where id = (select id from auth.users where email = 'aulia@contoh.com');
   update pendamping set user_id = (select id from auth.users where email = 'aulia@contoh.com') where nama = 'Aulia Rahmawati';
   ```

## Catatan
- Daftar pendamping awal dan kontak di footer masih **data contoh**. Ubah di Table Editor Supabase.
- Tombol SOS mencatat peringatan ke riwayat dan menampilkannya di dashboard keluarga, tetapi **belum mengirim WhatsApp/SMS otomatis**. Untuk itu perlu Edge Function dan layanan pengirim pesan.
- Kunci di `index.html` adalah *publishable key* yang memang aman dipasang di browser; keamanan data dijaga oleh Row Level Security.
