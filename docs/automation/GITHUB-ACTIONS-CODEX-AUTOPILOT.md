# Sukses CPNS — Copilot Free Parallel Pilot

## Tujuan dan status
Workflow ini mengganti jalur Codex API berbayar dengan GitHub Copilot CLI menggunakan Copilot Free dan token bawaan GitHub Actions. Tidak ada OPENAI_API_KEY, PAT, atau secret AI tambahan. Workflow tetap manual-only dan menghasilkan Draft PR.

## Kebijakan biaya Rp0 (WAJIB)
1. Copilot Free memiliki jatah GitHub AI Credits bulanan yang terbatas. Copilot CLI menggunakan AI Credits.
2. Pada akun pribadi, penggunaan melalui GITHUB_TOKEN di repository pribadi dibebankan ke jatah Copilot pemilik repository.
3. Pemilik wajib memastikan additional usage budget GitHub AI Credits = **US$0** dan tidak mengaktifkan pembelian tambahan/upgrade. Jika kuota gratis habis, hentikan penggunaan sampai reset bulanan.
4. Pastikan budget GitHub Actions untuk penggunaan tambahan juga US$0. Runner minutes gratis memiliki batas sesuai jenis repository dan paket.
5. Workflow ini tidak memiliki schedule, tidak melakukan retry otomatis, dan tidak berjalan pada pull_request. Pemilik menjalankan setiap slot secara manual.
6. Jika billing/entitlement tidak jelas, jangan jalankan workflow AI. Regression CI non-AI tetap dapat berjalan.

Referensi resmi:
- Copilot CLI in GitHub Actions: https://docs.github.com/en/copilot/concepts/agent-capabilities/agent-powered-workflows-and-operations/copilot-cli-in-github-actions
- GITHUB_TOKEN authentication: https://docs.github.com/en/copilot/how-tos/copilot-cli/use-copilot-cli-in-actions
- Individual AI Credits and overage: https://docs.github.com/en/copilot/concepts/billing-and-usage/individuals/billing
- GitHub Actions billing: https://docs.github.com/en/billing/concepts/product-billing/github-actions

## Cara kerja dua slot paralel
Buka Actions → Sukses CPNS Copilot Free Parallel Pilot → Run workflow.
- Pilih workstream dan satu task spesifik.
- Pilih slot-1 untuk agent pertama atau slot-2 untuk agent kedua.
- Jalankan dua workflow dispatch dengan slot berbeda agar keduanya dapat berjalan bersamaan.
- Maksimum dua slot berjalan; dispatch ulang pada slot yang sama akan mengantre.
- Setiap run menghasilkan branch dan Draft PR tersendiri.
- Tidak ada auto-dispatch backlog atau jadwal harian pada tahap pilot.

## Keamanan dan tata kelola
- Agent hanya memiliki contents: read dan copilot-requests: write. Tidak memiliki izin push, membuat PR, merge, atau deploy.
- Job publisher terpisah memiliki contents: write dan pull-requests: write; tidak menerima token Copilot.
- Copilot CLI dipatok ke versi 1.0.48 dan automatic update dimatikan.
- Tool CLI dibatasi ke read/write dan daftar perintah shell tertentu; tidak menggunakan --allow-all.
- Patch tetap divalidasi di producer dan publisher dengan allowlist workstream, secret scan, batas 60 file/5 MiB, dan penolakan symlink/submodule.
- Semua perubahan hanya menjadi Draft PR. Review Master, CI, dan persetujuan tetap wajib.
- Dilarang mengubah Production, Supabase remote, schema, RPC, RLS, grants, auth/session, Edge Functions, shared API, secret, billing, signing, atau deployment.
- Task yang keluar dari allowlist atau memerlukan persetujuan lintas-workstream harus berhenti dan dilaporkan.

## Batas kemampuan
Copilot Free mempunyai kuota terbatas dan bukan delapan lisensi agent independen. Dua slot adalah dua eksekusi paralel yang menggunakan kuota Copilot pemilik akun. Kuota habis berarti pekerjaan AI berhenti; tidak ada fallback berbayar. Dua slot juga tidak menjadikan seluruh 14 fungsi charter sebagai 14 agent runtime.

## Tahap berikutnya
Setelah pilot manual berhasil dan bukti biaya Rp0 tersedia:
1. Buat backlog labels dan dispatcher yang memilih dua issue independen.
2. Tambahkan QA triage otomatis dan laporan sprint.
3. Pertimbangkan scheduler hanya setelah batas kuota dan biaya Actions diverifikasi.
4. Jangan menambah concurrency melebihi dua sebelum evaluasi pemakaian.
