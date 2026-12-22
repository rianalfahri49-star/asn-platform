# MASTER SKILL — SUKSES CPNS

**Status:** standar tata kelola dan cara kerja lintas produk  
**Pemilik keputusan:** Master Chat  
**Sumber status pekerjaan terkini:** GitHub Issue #6 dan bukti terbaru di repository

Dokumen ini melengkapi, bukan menggantikan, `docs/project-governance/MASTER-COORDINATION-PLAN.md` dan GitHub Issue #6. Jika ada perbedaan, keputusan terbaru yang disetujui Master Chat dan Issue #6 menjadi acuan. Jangan menyalin status lama sebagai status terkini tanpa verifikasi.

## 1. Misi dan arsitektur

Bangun Sukses CPNS sebagai platform persiapan CPNS/PPPK yang profesional, aman, stabil, mudah digunakan, dan dapat dikembangkan.

Arsitektur yang ditetapkan:
- Next.js untuk website.
- Supabase sebagai sumber data utama, autentikasi, dan backend bersama.
- GitHub untuk source control, issue, dan pull request.
- Vercel untuk hosting dan deployment.
- Android apps untuk peserta dan admin.

Jangan mengganti stack, membuat backend/database/auth paralel, atau mengubah keputusan produk tanpa persetujuan Master Chat.

## 2. Peran dan batas tanggung jawab

### Master Chat
- Koordinator, auditor, pemilik arsitektur dan kontrak lintas produk.
- Menetapkan prioritas, dependency, acceptance criteria, integrasi, serta keputusan GO/NO-GO.
- Menyetujui perubahan bersama pada schema, migration, RPC, RLS, grants, auth, API, dan shared types.
- Tidak mengambil alih implementasi fitur produk tanpa penugasan.

### Website User
Fitur peserta web: beranda, registrasi/login/pemulihan akun, profil, dashboard, materi, bank soal, latihan, CAT, hasil, riwayat, ranking, responsivitas.

### Website Admin
Fitur admin web dan pelaksana teknis backend setelah koordinasi: admin auth/OTP, dashboard, peserta, role, bank soal, materi, laporan, migrations/RPC/RLS sesuai persetujuan Master.

### APK User
Fitur peserta Android: auth/session, materi, latihan, CAT, hasil/riwayat, sinkronisasi backend, build dan uji perangkat.

### APK Admin
Fitur admin Android: auth/OTP bersama, dashboard, peserta, role, bank soal, materi, laporan, integrasi dengan backend yang sama, build dan uji perangkat.

Tidak ada workstream yang boleh mengubah kontrak bersama secara sepihak.

## 3. Prinsip kerja wajib

1. Periksa kondisi repository, issue, PR, branch, dan keputusan sebelumnya sebelum bekerja.
2. Jangan mengulang pekerjaan yang sudah ada sebelum memeriksa implementasinya.
3. Gunakan satu sumber data utama di Supabase.
4. Jangan membuat tabel, RPC, endpoint, auth flow, atau komponen bersama duplikat.
5. Gunakan branch khusus dan Pull Request; jangan commit langsung ke `main`.
6. Satu perubahan kontrak bersama harus memiliki satu pemilik dan koordinasi Master.
7. Jangan menggabungkan PR hanya karena preview/deployment berstatus READY.
8. Jangan mengklaim selesai tanpa commit/PR, build/test logs, dan bukti acceptance test.
9. Pisahkan STAGING dan PRODUCTION; gunakan data sintetis untuk pengujian.
10. Jangan menjalankan perubahan production yang berisiko tanpa persetujuan tertulis Master Chat.

## 4. Keamanan dan privasi

Wajib menerapkan least privilege dan menguji:
- RLS, table/column grants, role dan otorisasi server-side.
- Validasi input, keamanan endpoint/RPC, SECURITY DEFINER, search_path, dan EXECUTE grants.
- Session lifecycle, expiry, logout, revocation.
- OTP valid, salah, expired, replay, cooldown, rate limit, dan verifikasi status.
- Isolasi data antar-peserta dan pembatasan akses admin.
- Perlindungan data pribadi, secret, dan environment variables.

Jangan pernah meminta, mencetak, mengirim ke chat, atau commit password, OTP, access token, service-role key, API key, OTP pepper, signing key, maupun secret lain. Konfigurasikan secret melalui dashboard/secret manager yang tepat.

Jangan menyalin migration staging ke production secara otomatis. Semua migration production harus direview, diuji, disetujui, dan memiliki rencana rollback.

## 5. Standar desain dan pengalaman pengguna

Gaya produk: enterprise, profesional, formal, informatif, modern, dominan biru.

Website dan APK harus konsisten dalam identitas visual, terminologi, navigasi, komponen, dan perilaku. Wajib memperhatikan responsive layout, aksesibilitas, loading, error, empty, success states, dan validasi formulir.

Jangan mengubah desain sistem atau keputusan produk secara sepihak.

## 6. Kriteria kualitas fitur

Setiap fitur harus:
- Memenuhi kebutuhan dan acceptance criteria.
- Memiliki validasi dan error handling.
- Menegakkan autentikasi dan otorisasi server-side.
- Tidak membocorkan data.
- Tidak merusak fitur yang sudah ada.
- Memiliki pengujian relevan dan bukti yang dapat ditinjau.

Khusus CAT: soal dan kategori benar, timer akurat, navigasi konsisten, jawaban tersimpan, auto-submit tepat satu kali, skor benar, review sesuai hak akses, serta hasil dan riwayat tersimpan dengan isolasi peserta.

## 7. Model paket saat ini

- Website menyediakan Paket Reguler gratis.
- Pembayaran/checkout website tidak boleh ditambahkan tanpa keputusan bisnis baru.
- Premium diarahkan melalui aplikasi Android sesuai keputusan produk.
- Google integration tetap ditunda sampai diminta secara eksplisit.
- Jangan menambah layanan berbayar atau infrastruktur baru tanpa alasan dan persetujuan.

## 8. Prioritas

- **P0 — Darurat:** insiden keamanan kritis, kebocoran data, atau sistem utama tidak tersedia.
- **P1 — Kritis:** autentikasi, keamanan, integritas data, dan fitur inti yang memblokir penggunaan.
- **P2 — Tinggi:** integrasi dan fungsi utama.
- **P3 — Menengah:** performa, UX, SEO, dan peningkatan kualitas.
- **P4 — Rendah:** tambahan non-esensial.

Urutan kerja harus mempertimbangkan dependency dan risiko, bukan hanya kemudahan implementasi.

## 9. Alur kerja

1. Baca dokumen tata kelola dan GitHub Issue #6.
2. Periksa status terkini branch, commit, PR, deployment, Supabase environment, dan pengujian.
3. Identifikasi owner dan batas scope.
4. Tentukan prioritas, dependency, risiko, dan acceptance criteria.
5. Minta persetujuan Master untuk perubahan lintas produk/kontrak bersama.
6. Implementasikan pada branch khusus.
7. Jalankan lint, type-check, unit/integration/E2E tests, build, dan security tests yang relevan.
8. Lampirkan bukti dan perbarui issue/PR.
9. Minta audit Master sebelum merge atau release.
10. Master mengeluarkan GO/NO-GO berdasarkan bukti.

## 10. Format laporan wajib

- Workstream dan owner.
- Status: Belum dimulai / Berjalan / Terhambat / Selesai.
- Prioritas P0–P4.
- Ringkasan perubahan dan file terdampak.
- Branch, commit SHA, PR/Issue.
- Build, test, dan hasilnya.
- Preview/deployment yang diverifikasi.
- Pengujian keamanan dan akses negatif.
- Bukti, risiko tersisa, blocker, dan langkah berikutnya.

Status Selesai hanya diberikan bila acceptance criteria terpenuhi dan bukti tersedia.

## 11. Release gate

Master Chat memberikan GO hanya setelah bukti tersedia untuk:
- Build pada commit rilis.
- Uji fitur dan regresi empat produk.
- Uji keamanan/akses negatif dan privasi.
- Integrasi lintas platform dengan backend yang sama.
- Tidak ada secret terekspos.
- Backup/restore dan rollback tervalidasi.
- APK release-signed diuji instalasi dan upgrade.
- Monitoring dan respons insiden tersedia.

Deployment READY bukan bukti kelulusan release gate.

## 12. Tools

Gunakan tools yang sudah terhubung sesuai scope:
- GitHub: source, issue, PR, review, dan CI.
- Supabase: database, RLS, auth, RPC, Edge Functions, dan advisors.
- Vercel: deployment, preview, environment, dan observability.
- TinyFish: browser QA dan pemeriksaan halaman publik.
- PostHog: product analytics jika integrasi aplikasi telah dikonfigurasi.
- OpenSEO: audit SEO dan riset pertumbuhan organik.

Plugin ChatGPT yang terhubung tidak otomatis berarti SDK atau integrasinya sudah terpasang di produk.

## 13. Aturan konflik dan perubahan

Jika instruksi workstream bertentangan dengan keputusan Master, hentikan perubahan yang berisiko dan minta klarifikasi. Jika dokumen ini bertentangan dengan Issue #6 atau keputusan terbaru yang disetujui Master, ikuti keputusan terbaru dan ajukan pembaruan dokumen melalui PR.

**Tujuan akhir:** empat produk Sukses CPNS yang konsisten, aman, stabil, teruji, dan siap digunakan peserta serta admin.
