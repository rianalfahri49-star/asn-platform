# GitHub Actions Codex Autopilot — Sukses CPNS

## Tujuan
Workflow `.github/workflows/sukses-cpns-codex-autopilot.yml` menjalankan satu tugas aman dengan Codex, menyimpan patch sebagai artifact, lalu membuka **Draft PR** terpisah untuk ditinjau. Workflow tidak pernah merge atau deploy.

## Prasyarat aktivasi
1. PR instalasi workflow ini harus ditinjau dan digabung ke `main` oleh Master.
2. Aktifkan GitHub Actions untuk repository.
3. Tambahkan repository Actions secret bernama `OPENAI_API_KEY` melalui:
   **Settings → Secrets and variables → Actions → New repository secret**.
4. Jangan menaruh API key di file, issue, commit, atau chat. Jangan memakai API key Production/Supabase.
5. OpenAI API billing terpisah dari langganan ChatGPT; tetapkan budget/usage limit di platform API sebelum mengaktifkan jadwal.

## Cara menjalankan manual
Buka **Actions → Sukses CPNS Codex Autopilot → Run workflow**.
- `target_ref`: `main` atau branch workstream yang memang ingin dikerjakan.
- `workstream`: pilih satu area agar batas tanggung jawab tidak tumpang tindih.
- `task`: isi satu tugas spesifik. Jika kosong, agent diminta memilih satu tugas aman dari repository.

Hasil perubahan akan menjadi Draft PR pada branch `codex/autopilot-<run-id>`. Periksa diff, bukti test, dan CI sebelum keputusan Master.

## Jadwal
Setelah workflow digabung ke `main`, jadwal mingguan berjalan setiap Senin pukul 01.00 WIB (cron Minggu 18.00 UTC). Setiap run dapat memakai kuota API. Ubah jadwal hanya setelah mengevaluasi biaya dan kualitas hasil.

## Isolasi keamanan
- Job Codex hanya memiliki `contents: read`, sandbox `workspace-write`, dan `drop-sudo`.
- Job pembuat PR terpisah memiliki `contents: write` dan `pull-requests: write`, tetapi tidak menerima OpenAI API key.
- Codex tidak diberi izin merge, deploy, mengubah Supabase remote, membaca secret, atau memodifikasi kontrak database/auth bersama.
- Semua hasil berupa Draft PR; review manusia/Master dan CI tetap wajib.
- Prompt tidak boleh dianggap sebagai pengganti audit keamanan atau acceptance test.

## Batas kemampuan
GitHub Actions dapat menjalankan agent dan mengusulkan perubahan, tetapi tidak menjamin setiap tugas selesai otomatis. Pekerjaan yang memerlukan akun uji, mailbox, akses SSO, secret, persetujuan perubahan backend, perangkat Android fisik, atau keputusan produk tetap akan dilaporkan sebagai blocker.
