# Master Coordination Plan — Sukses CPNS

**Status dokumen:** baseline koordinasi dan audit awal  
**Tanggal audit:** 30 November 2026  
**Repository:** `rianalfahri49-star/asn-platform`  
**Production baseline:** `main` @ `b58d148a05454a20fc029c256e8694a707001319`

Dokumen ini menjadi sumber acuan pembagian kerja lintas-chat. Dokumen ini tidak mengubah aplikasi, database, konfigurasi deployment, atau kredensial produksi.

## 1. Tujuan dan aturan utama

Sukses CPNS terdiri dari empat produk yang memakai satu backend dan satu model data:

1. Website User
2. Website Admin
3. APK User
4. APK Admin

**Master Chat** menjadi pusat koordinasi, pengendali perubahan bersama, auditor, dan pemberi keputusan kelayakan. Empat chat produk menjadi pelaksana teknis pada wilayah masing-masing.

Prinsip wajib:
- Satu repository utama, satu branch produksi (`main`), satu proyek Supabase pusat.
- Tidak ada perubahan langsung ke `main` untuk pekerjaan fitur/perbaikan; gunakan branch dan pull request.
- Tidak ada perubahan skema database, RPC, RLS, grant, autentikasi, atau kontrak API tanpa pemberitahuan dan persetujuan koordinasi Master Chat.
- Jangan membuat tabel, fungsi, endpoint, atau mekanisme autentikasi duplikat sebelum memeriksa implementasi yang sudah ada.
- Setiap klaim selesai harus memiliki bukti commit/PR, hasil build, dan pengujian yang relevan.
- Google integration tetap ditunda sampai diminta secara eksplisit.
- Model layanan website saat ini: Paket Reguler gratis; Premium direncanakan melalui aplikasi. Jangan menambahkan checkout/pembayaran website tanpa keputusan bisnis baru.

## 2. Infrastruktur dan baseline terverifikasi

| Komponen | Kondisi audit |
|---|---|
| GitHub | `rianalfahri49-star/asn-platform` |
| Branch produksi | `main` pada commit `b58d148a05454a20fc029c256e8694a707001319` |
| Supabase | Project `suksescpns`, ref `xrkrzzfcyobrcauxtzaj`, status `ACTIVE_HEALTHY`, PostgreSQL 17.12 |
| Vercel | Project `suksescpns`, framework Next.js |
| Produksi Vercel | Deployment dari `main` @ `b58d148a05454a20fc029c256e8694a707001319` berstatus READY |
| Supabase Edge Functions | Belum ada fungsi terdaftar di project produksi pada saat audit |
| Migrasi Supabase | 18 catatan migrasi remote; perlu rekonsiliasi dengan file migrasi repository sebelum perubahan skema berikutnya |
| Proteksi branch | Branch `main` belum mengaktifkan branch protection / required status checks |

Catatan deployment:
- Deployment production terakhir yang diperiksa berstatus READY dan menunjuk ke `main`.
- Ada deployment preview terbaru pada branch `feat/admin-mobile-flutter` yang gagal build karena TypeScript mencoba memproses import Deno `npm:@supabase/supabase-js@2` dari `supabase/functions/admin-email-otp/index.ts`.
- Preview dari branch `feature/admin-console-integration` tercatat READY. Jangan menyamakan kegagalan preview branch APK Admin dengan kondisi deployment production.

## 3. Temuan audit yang harus ditindaklanjuti

### 3.1 Keamanan database dan autentikasi

Temuan positif:
- RLS aktif pada tabel inti yang diperiksa.
- Hak SELECT untuk kolom `correct_answer`, `explanation`, dan `option_scores` pada tabel `questions` tidak diberikan kepada role `anon` maupun `authenticated`.
- Kebijakan soal dan materi membatasi konten peserta ke konten terbit dan sesuai hak paket.
- RPC pengumpulan ujian memvalidasi autentikasi dan format jawaban.

Temuan yang memerlukan tindak lanjut:
- Supabase Security Advisor memperingatkan lima fungsi SECURITY DEFINER yang dapat dipanggil oleh role authenticated; `get_leaderboard()` juga dapat dipanggil anon. Tinjau setiap fungsi, search_path, validasi pemanggil, kepemilikan data, dan hak EXECUTE. Leaderboard publik harus tetap hanya mengembalikan agregat peserta yang memilih tampil.
- Fungsi `admin_list_students()` saat ini memeriksa `app_metadata.role` dan hanya memeriksa OTP jika tabel sesi OTP sudah ada; `get_admin_questions()` di produksi saat ini hanya memeriksa role admin dan belum memeriksa OTP. Karena tabel OTP belum ada dan Edge Function belum terdaftar di produksi, operasi admin belum dilindungi OTP pada level backend. Migrasi OTP pada PR #4 menambahkan pemeriksaan OTP ke RPC dan kebijakan admin, tetapi masih staged dan belum diterapkan.
- Supabase Auth Leaked Password Protection belum aktif.
- Role anon masih memiliki grant SELECT tingkat tabel pada beberapa tabel privat seperti profil, riwayat ujian, transaksi, dan langganan. RLS saat ini membatasi baris, tetapi grant harus diperketat dengan prinsip least privilege dan diuji ulang.
- Terdapat beberapa kebijakan RLS permissive yang tumpang tindih; tinjau dampak keamanan dan performanya, jangan menghapus kebijakan tanpa uji regresi.
- Main Website Admin masih menggunakan login email/password dan melakukan SELECT langsung terhadap `correct_answer` dan `explanation`, padahal SELECT kolom tersebut telah dicabut. Halaman admin produksi perlu diselaraskan ke RPC admin yang sudah ada atau implementasi aman setara. Ini adalah ketidaksesuaian implementasi yang harus diuji dan diperbaiki oleh tim Website Admin.
- Audit ini belum membuktikan seluruh skenario serangan melalui klien anon/authenticated; pengujian negatif tetap wajib.

### 3.2 Struktur dan migrasi

- Repository main memuat file migrasi SQL, sedangkan daftar migrasi remote menunjukkan 18 versi dengan penamaan versi yang tidak identik secara langsung dengan file yang ditemukan di main.
- Sebelum menambah atau mengubah skema, tim Website Admin wajib membuat matriks: nama file, versi repository, versi remote, status sudah diterapkan/belum, dan checksum/tujuan migrasi.
- Jangan menerapkan ulang migrasi, mengubah migration history, atau menjalankan DDL produksi hanya untuk menyamakan daftar sebelum perbedaan dipahami.
- Semua migrasi baru harus memiliki nama/versi unik, dapat ditinjau, dan diuji pada lingkungan non-production terlebih dahulu.

### 3.3 Admin console dan APK Admin

Pull request yang terpantau:
- PR #4 — Website Admin console integration, branch `feature/admin-console-integration`, draft; preview READY. OTP SQL dan Edge Function masih berupa source dan belum aktif di produksi.
- PR #2 — Flutter Admin integration, branch `feat/admin-mobile-flutter` dengan base `feature/admin-console`, draft.
- PR #1 — Flutter Admin app, branch `feat/admin-mobile-flutter` dengan base `main`, draft.

Ketiga PR tersebut memiliki area yang saling bersinggungan. Jangan menggabungkan PR #1 dan PR #2 langsung ke `main`. Gunakan PR #4 sebagai acuan implementasi Website Admin terbaru, lalu konsolidasikan APK Admin melalui satu jalur integrasi yang disepakati. Pertahankan PR draft sampai source, build, OTP live, dan uji akses lolos.

## 4. Pembagian tanggung jawab

| Chat | Pemilik pekerjaan | Batas tanggung jawab |
|---|---|---|
| Master Chat | Arsitektur, roadmap, penugasan, koordinasi perubahan bersama, audit, integrasi, release gate | Tidak mengambil alih implementasi fitur produk tanpa penugasan |
| Website Admin | Backend contract, migrasi/RLS/RPC setelah persetujuan Master, autentikasi admin web, dashboard dan modul operasional web | Tidak mengubah kontrak bersama secara sepihak |
| Website User | UI Celadon, alur peserta web, materi, latihan, CAT, hasil, progres, responsivitas | Tidak membuat backend atau autentikasi paralel |
| APK User | Fitur peserta Android, sesi, materi, latihan, CAT, hasil, sinkronisasi | Tidak mengubah schema/API pusat secara sepihak |
| APK Admin | Fitur admin Android, login + OTP, dashboard dan manajemen operasional | Tidak membuat sistem admin/backend terpisah |

Website Admin menjadi **pelaksana koordinator teknis backend**, tetapi keputusan perubahan bersama tetap melalui Master Chat.

## 5. Urutan kerja dan dependency

### Tahap A — Master Chat: bekukan baseline dan kontrak
- Sampaikan baseline commit, proyek Supabase, dan deployment ke empat chat.
- Tetapkan daftar endpoint/RPC, tabel, kolom, role, dan aturan sesi yang sudah ada.
- Tetapkan pemilik setiap folder/file/modul.
- Rekonsiliasi migration history.
- Buat daftar blocker dan kriteria penerimaan.

**Gate A:** keempat chat memahami kontrak yang sama dan tidak membuat implementasi duplikat.

### Tahap B — Website Admin: amankan fondasi bersama
- Perbaiki ketidaksesuaian halaman admin yang membaca kolom jawaban secara langsung.
- Audit grant, RLS, RPC SECURITY DEFINER, search_path, dan hak EXECUTE.
- Aktifkan leaked password protection setelah pengujian kompatibilitas.
- Selesaikan konfigurasi sender email dan secrets OTP; deploy Edge Function hanya setelah source dan uji aman.
- Pastikan admin web dan mobile memakai kebijakan OTP dan sesi yang sama.

**Gate B:** uji anon, peserta biasa, admin tanpa OTP, dan admin terverifikasi menunjukkan hasil akses yang tepat.

### Tahap C — Empat chat menyelesaikan produk masing-masing
- Website User: pengalaman belajar web dan seluruh alur peserta.
- Website Admin: konsol operasional dan pengelolaan data.
- APK User: pengalaman belajar Android.
- APK Admin: pengelolaan operasional Android.

Setiap produk mengonsumsi kontrak backend yang disepakati; perubahan kontrak kembali ke Gate A/B.

**Gate C:** setiap produk lulus build, pemeriksaan tipe/lint, dan pengujian fitur pada branch/preview masing-masing.

### Tahap D — Integrasi empat produk
- Satu akun peserta dapat digunakan sesuai kebijakan pada web dan APK.
- Soal/materi yang dibuat admin tampil konsisten pada web dan APK peserta.
- Jawaban dan hasil ujian tersimpan satu kali dan dapat dibaca sesuai hak akses.
- Aktivitas peserta tercermin pada dashboard/laporan admin.
- OTP admin konsisten pada website dan APK Admin.

**Gate D:** bukti uji end-to-end lintas produk tersedia.

### Tahap E — Uji kelayakan dan peluncuran
- Uji regresi, akses tidak sah, privasi, performa, backup/restore, dan error monitoring.
- Uji instalasi dan upgrade APK release-signed.
- Verifikasi domain, deployment production, dan prosedur rollback.
- Master Chat mengeluarkan keputusan GO / NO-GO.

## 6. Aturan branch, file, dan perubahan database

1. Pekerjaan baru dibuat dari baseline yang disepakati dan memakai branch khusus.
2. Setiap PR menjelaskan scope, file yang disentuh, dependensi, migration, risiko, serta bukti pengujian.
3. Satu file/fungsi bersama hanya memiliki satu pemilik perubahan aktif pada satu waktu.
4. Perubahan pada `supabase/migrations/**`, `supabase/functions/**`, auth, RLS, RPC, dan shared types wajib diberitahukan ke semua chat terdampak.
5. Tidak ada dua chat membuat migration untuk perubahan yang sama.
6. Jangan memasukkan service-role key, Resend key, OTP pepper, signing key, atau secret lain ke repository atau aplikasi klien.
7. Tidak ada merge ke `main` sebelum review, CI/build, preview, dan acceptance criteria lulus.
8. Branch `main` saat ini belum terlindungi; usulkan branch protection dan required checks sebelum volume perubahan meningkat.

## 7. Kriteria penerimaan per produk

### Website User
- Pendaftaran, login, pemulihan akun, profil, dan sesi.
- Materi, latihan, pembahasan, CAT, timer, auto-submit, hasil, dan riwayat.
- Tidak dapat membaca kunci jawaban/skor opsi sebelum hak review diberikan.
- Responsif pada ponsel, tablet, desktop.

### Website Admin
- Email/password + OTP email; OTP sekali pakai, kedaluwarsa, rate-limited, dan sesi terverifikasi.
- Dashboard, peserta, soal, materi, analitik, transaksi sesuai model layanan.
- Setiap aksi menolak akun non-admin dan admin yang belum terverifikasi OTP.

### APK User
- Login/sesi aman, materi/soal, latihan, CAT, hasil, riwayat.
- Sinkronisasi dengan website dan ketahanan jaringan/error.
- APK release ditandatangani dengan signing key produksi yang disimpan aman.

### APK Admin
- Email/password + OTP yang sama dengan web admin.
- Dashboard dan fungsi pengelolaan sesuai hak akses.
- Tidak menyimpan secret server di APK.
- APK release ditandatangani dan diuji instalasi/upgrade.

## 8. Format laporan wajib tiap chat

Setiap chat mengirim:
1. Produk dan tanggal laporan.
2. Selesai / dalam proses / belum dimulai.
3. File dan modul yang diubah.
4. Branch, commit, dan PR.
5. Build/lint/test yang dijalankan beserta hasil.
6. Preview/deployment dan status.
7. Uji keamanan/akses yang dilakukan.
8. Kendala dan dependency lintas-chat.
9. Status: belum siap / perlu revisi / siap diaudit.

## 9. Release gate Master Chat

Status **LULUS** hanya diberikan jika ada bukti:
- Build produksi sukses pada commit yang akan dirilis.
- Uji fitur dan regresi lulus.
- Uji negatif hak akses lulus.
- Integrasi empat produk lulus.
- Tidak ada secret terekspos.
- Backup dan prosedur rollback tersedia.
- APK release-signed telah diuji.
- Domain dan deployment dapat diakses sesuai kebijakan.

Deployment READY saja tidak cukup untuk status LULUS.

---
**Catatan:** dokumen ini adalah baseline audit dan koordinasi pada 30 November 2026. Perubahan kondisi setelah tanggal tersebut harus diverifikasi melalui GitHub, Supabase, dan Vercel sebelum status diperbarui.
