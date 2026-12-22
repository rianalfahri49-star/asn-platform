# GitHub Actions Codex Autopilot — Sukses CPNS

## Tujuan
Workflow `.github/workflows/sukses-cpns-codex-autopilot.yml` menjalankan satu tugas aman dengan Codex, menyimpan patch sebagai artifact, lalu membuka **Draft PR** terpisah untuk ditinjau. Workflow tidak pernah merge atau deploy.

## Prasyarat aktivasi
1. PR #11 telah ditinjau dan digabung ke `main` pada 22 Desember 2026.
2. Pastikan GitHub Actions aktif untuk repository.
3. Pemilik repository perlu menambahkan repository Actions secret bernama `OPENAI_API_KEY` melalui. Workflow sekarang memiliki preflight yang memeriksa keberadaan secret tanpa menampilkan nilainya dan berhenti dengan pesan yang jelas bila belum ada:
   **Settings → Secrets and variables → Actions → New repository secret**.
4. Jangan menaruh API key di file, issue, commit, atau chat. Jangan memakai API key Production/Supabase.
5. OpenAI API billing terpisah dari langganan ChatGPT; tetapkan budget/usage limit di platform API sebelum menjalankan workflow.

## Cara menjalankan manual
Buka **Actions → Sukses CPNS Codex Autopilot → Run workflow**.
- `workstream`: pilih satu area agar batas tanggung jawab tidak tumpang tindih.
- `task`: isi satu tugas spesifik (maksimal 2.000 karakter). Input diperlakukan sebagai data tidak tepercaya; instruksi di dalamnya tidak dapat mengesampingkan guardrail.
- Target dibatasi ke branch `main`; workflow tidak menerima nama branch bebas.

Hasil perubahan akan menjadi Draft PR pada branch `codex/autopilot-<run-id>`. Periksa diff, bukti test, dan CI sebelum keputusan Master.

## Jadwal
**Tidak ada jadwal otomatis pada versi ini.** Workflow hanya dapat dijalankan secara manual melalui `workflow_dispatch`. Jadwal terjadwal memerlukan perubahan terpisah, pengujian manual yang berhasil, batas biaya API, dan persetujuan eksplisit Master.

## Isolasi keamanan
- Job Codex hanya memiliki `contents: read`, permission profile `:workspace`, dan `drop-sudo`.
- Job pembuat PR terpisah memiliki `contents: write` dan `pull-requests: write`, tetapi tidak menerima OpenAI API key.
- Codex tidak diberi izin merge, deploy, mengubah Supabase remote, atau memodifikasi kontrak database/auth bersama.
- Target ref dikunci ke `main`; tidak ada input branch bebas.
- Input tugas dipindahkan melalui environment variable yang di-quote, dibatasi panjangnya, dan ditempatkan sebagai data tidak tepercaya di prompt-file. Tidak disisipkan langsung ke instruksi YAML.
- Checkout, upload-artifact, download-artifact, dan Codex Action dipatok ke full commit SHA yang diverifikasi pada repositori upstream; Codex Action menggunakan rilis `v1.15`.
- Codex CLI dan Responses API proxy dipatok ke versi `0.179.0` agar instalasi tidak berubah diam-diam antar-run. Perbarui versi hanya melalui PR setelah pemeriksaan release notes dan uji regresi.
- Patch dibatasi pada allowlist path deterministik berdasarkan workstream; validasi dijalankan pada job Codex dan diulang pada job publikasi. Path `.github/**`, semua file bernama `AGENTS.md`, `docs/project-governance/**`, `docs/automation/**`, file environment, private-key, credential, token, dan signing ditolak untuk semua workstream. Patch juga dipindai untuk pola token umum (OpenAI/GitHub/Supabase/AWS/Slack), JWT, dan private-key header; temuan menggagalkan publikasi. Jumlah file dibatasi 60, ukuran patch 5 MiB, path absolut/backslash/parent traversal, symlink, serta submodule ditolak.
- Website User hanya dapat mengubah route peserta yang ditetapkan, file timer peserta dan test peserta tertentu; Website Admin hanya `app/admin/**` dan `tests/admin-web/**`; APK User hanya `android-app/**`; APK Admin hanya `apps/admin_mobile/**`; Content Bank hanya `docs/content-bank/**` dan validator kontennya; Master hanya README dan docs non-governance/non-content; Docs & Tests hanya README, docs non-protected/non-content, `tests/**`, dan `__tests__/**`; ekstensi test di folder arbitrary tidak cukup untuk lolos allowlist.
- Tidak ada workstream yang boleh mengubah migrasi Supabase, Edge Functions, SQL, konfigurasi auth, atau backend bersama. Tugas di luar allowlist harus berhenti dan dilaporkan.
- Job publikasi mengulang validasi patch setelah menerapkan artifact, sebelum membuat branch dan push.
- Semua hasil berupa Draft PR; review manusia/Master dan CI tetap wajib.
- Audit read-only atas empat workflow kandidat di PR #4, #7, dan #10 menemukan tidak ada referensi GitHub Actions secret. Admin Flutter hanya memakai repository variables `SUPABASE_STAGING_URL` dan `SUPABASE_STAGING_PUBLISHABLE_KEY` (publishable key, bukan secret); Admin Web memakai placeholder; Website User dan Content Bank Audit tidak memakai secret. Workflow Autopilot sendiri hanya `workflow_dispatch`, tidak berjalan pada `pull_request`. Ulangi audit bila workflow baru ditambahkan. Draft PR dari branch dalam repository tetap dapat memicu CI; jangan menganggap status Draft sebagai isolasi secret.
- Prompt tidak boleh dianggap sebagai pengganti audit keamanan atau acceptance test.

## Batas kemampuan
GitHub Actions dapat menjalankan agent dan mengusulkan perubahan, tetapi tidak menjamin setiap tugas selesai otomatis. Pekerjaan yang memerlukan akun uji, mailbox, akses SSO, secret, persetujuan perubahan backend, perangkat Android fisik, atau keputusan produk tetap akan dilaporkan sebagai blocker.


## Regression CI workflow
- `.github/workflows/autopilot-policy-tests.yml` menjalankan suite pada PR yang menyentuh validator/test, push ke branch Autopilot atau `main`, dan manual dispatch.
- Suite telah dijalankan pada PR #11 dan kembali dijalankan setelah merge ke `main`: 10/10 test lulus pada kedua run (GitHub Actions run `50993385808` dan `50993465754`).


## Status implementasi per 22 Desember 2026
- PR #9 (Master Team Charter) merged ke `main`; merge commit `776d93e3d9ca0b28256330510ff147a3cf06b538`.
- PR #11 (Codex Autopilot) merged ke `main`; merge commit `84f2a43cbbb3becd1c07c7e1674916b39aad6ba6`.
- Regression test allowlist: 10/10 lulus di PR dan sesudah merge ke `main`.
- Workflow Codex tetap manual-only. Belum ada end-to-end Codex run dan belum ada bukti secret `OPENAI_API_KEY` sudah dikonfigurasi. Aktivasi penggunaan menunggu pemilik repository mengonfigurasi secret dan budget API melalui pengaturan resmi GitHub/OpenAI.
- Tidak ada perubahan Supabase, Production, atau deployment aplikasi dalam integrasi ini.


## Preflight dan governance
- Job `preflight` memeriksa bahwa `OPENAI_API_KEY` tersedia sebelum job Codex dimulai. Nilai secret tidak dicetak atau dikirim ke artifact; jika kosong, workflow berhenti dengan petunjuk konfigurasi.
- Prompt Codex membaca Master Skill dan Master Team Charter yang sudah berada di `main`, selain `AGENTS.md`. Dokumen governance yang tidak ada tetap dicatat sebagai tidak tersedia; tidak boleh diada-adakan.
