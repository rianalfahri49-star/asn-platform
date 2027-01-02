# Audit Kualitas Bank Soal SKD + SKB Auditor Ahli Pertama

**Tanggal pemeriksaan:** 21 Desember 2026  
**Branch:** `content/skd-skb-auditor-bank-v1`  
**PR:** #10 — draft, belum merge  
**Jenis pemeriksaan:** audit statis struktur, ID, opsi, kunci/skor, dan pola pembahasan  
**Status:** KUANTITAS TERVERIFIKASI; MUTU AKADEMIK BELUM DISETUJUI

## 1. Ringkasan hasil

| Kategori | Jumlah terverifikasi | Rentang ID | ID hilang/ganda | Opsi A–E | Kunci/skor terstruktur |
|---|---:|---|---|---|---|
| TWK | 200 | 01–200 | Tidak ditemukan | 5 per soal | Lulus pemeriksaan format |
| TIU | 200 | 01–200 | Tidak ditemukan | 5 per soal | Lulus pemeriksaan format |
| TKP | 200 | 01–200 | Tidak ditemukan | 5 per soal | 28 format skor lama + 172 format skor pengayaan |
| SKB Auditor Ahli Pertama | 200 | 01–200 | Tidak ditemukan | 5 per soal | Lulus pemeriksaan format |
| **Total** | **800** | | | | |

Pemeriksaan dilakukan terhadap 13 dokumen bank soal pada branch ini. Tidak ditemukan ID soal ganda atau rentang ID yang bolong. Setiap soal yang dipindai mempunyai lima label opsi A–E.

Untuk TKP, 28 soal awal menggunakan format peta skor A–E dan 172 soal pengayaan menggunakan skor pada setiap opsi serta penanda respons dengan skor tertinggi. Pemeriksaan format pengayaan menemukan lima opsi dan penanda jawaban tertinggi yang konsisten dengan skor maksimum pada seluruh 172 item.

## 2. Temuan mutu yang menghalangi publikasi

### 2.1 TWK — perlu penulisan ulang pembahasan pengayaan

- Delapan pola pembahasan generik berulang, masing-masing muncul sekitar 19 kali pada batch pengayaan.
- Pembahasan belum cukup menjelaskan mengapa opsi benar tepat dan mengapa distraktor salah.
- Pemeriksaan format tidak membuktikan ketepatan hukum, sejarah, konstitusi, atau substansi kebangsaan.
- Perlu pemeriksaan sumber dan tahun berlaku.

### 2.2 TIU — perlu validasi penalaran dan tingkat kesulitan

- Struktur 200 soal, lima opsi, dan kunci lolos pemeriksaan format.
- Belum dilakukan pembuktian independen untuk seluruh operasi hitung, pola, analogi, silogisme, dan penalaran.
- Belum ada pengukuran tingkat kesulitan, daya pembeda, atau analisis distraktor.
- Cakupan figural memerlukan aset visual dan pemeriksaan tampilan tersendiri; keberadaan 200 ID tidak membuktikan aset figural sudah tersedia atau tervalidasi.

### 2.3 TKP — perlu standardisasi dan review skoring

- 28 soal awal dan 172 soal pengayaan menggunakan dua representasi skor yang berbeda.
- Dua format tersebut perlu dinormalisasi menjadi satu kontrak data sebelum impor ke bank soal aplikasi.
- Skala merupakan simulasi internal, bukan bobot resmi BKN.
- Perlu reviewer menilai urutan skor setiap opsi, konsistensi perilaku yang dinilai, dan kewajaran situasi.
- Pembahasan pengayaan perlu menjelaskan trade-off tiap respons, bukan hanya mengulang alasan pilihan dengan skor tertinggi.

### 2.4 SKB Auditor Ahli Pertama — perlu review substansi oleh ahli

- ID 01–200 dan struktur opsi/kunci lolos pemeriksaan format.
- Pada 116 soal pengayaan SKB-85–200, pola pembahasan generik yang sama ditemukan berulang.
- Distraktor pada batch pengayaan perlu ditingkatkan agar mencerminkan miskonsepsi audit yang realistis, bukan opsi salah yang mudah dieliminasi.
- Perlu validasi terhadap standar audit intern pemerintah, kode etik, manajemen risiko, pengendalian intern, kecurangan, bukti dan sampling, audit kinerja/kepatuhan, audit TI, pelaporan, dan tindak lanjut.
- Reviewer harus memastikan acuan standar/regulasi yang dipakai masih berlaku pada tahun seleksi yang dituju.
- Jangan menyebut soal sebagai soal resmi BKN.

## 3. Batas pemeriksaan

Pemeriksaan ini adalah validasi statis dokumen. Pemeriksaan ini **tidak** membuktikan:
- Kebenaran akademik setiap jawaban.
- Tidak adanya kemiripan semantik atau soal yang menguji kompetensi sama dengan redaksi berbeda.
- Kesesuaian kisi-kisi dengan pengumuman instansi tertentu.
- Validitas psikometrik, tingkat kesulitan, dan daya pembeda.
- Kesiapan schema, API, impor, tampilan, penyimpanan, atau penyajian soal dalam aplikasi.
- Kesiapan publikasi atau status resmi BKN.

## 4. Checklist tindak lanjut konten

### P0 — sebelum bank soal dipakai untuk simulasi publik
- [ ] Tetapkan reviewer substansi untuk TWK, TIU, TKP, dan SKB.
- [ ] Normalisasi format skor TKP menjadi satu schema internal.
- [ ] Verifikasi seluruh kunci dan skor secara independen.
- [ ] Perbaiki pembahasan TWK pengayaan yang berulang.
- [ ] Tulis ulang pembahasan SKB-85–200 dengan alasan spesifik sesuai kompetensi dan konteks.
- [ ] Review distraktor SKB-85–200 agar realistis dan tidak generik.
- [ ] Validasi sumber dan regulasi SKB Auditor terhadap ketentuan terbaru.

### P1 — sebelum integrasi aplikasi
- [ ] Audit duplikasi semantik antar 800 soal.
- [ ] Tetapkan topik, subtopik, kompetensi, tingkat kesulitan, sumber, tahun berlaku, dan reviewer pada setiap soal.
- [ ] Validasi soal TIU numerik/verbal/figural secara terpisah.
- [ ] Siapkan dan QA aset figural pada mobile, tablet, dan desktop.
- [ ] Tetapkan kontrak kategori dan skoring dengan persetujuan Master; jangan menambah schema sendiri.
- [ ] Uji impor dan ekspor bank soal tanpa membocorkan kunci/pembahasan kepada peserta sebelum submit.
- [ ] Uji render soal, opsi, gambar, skor, pembahasan, dan hasil pada Website User dan APK User.

### P2 — sebelum publikasi final
- [ ] Lakukan uji coba terbatas dan analisis tingkat kesulitan/daya pembeda.
- [ ] Revisi soal berdasarkan hasil uji coba.
- [ ] Catat reviewer dan tanggal persetujuan setiap soal.
- [ ] Tetapkan status editorial: draft, reviewed, approved, published.
- [ ] Buat versi bank soal per tahun seleksi dan instansi bila diperlukan.
- [ ] Minta persetujuan Master untuk promosi konten ke lingkungan produksi.

## 5. Keputusan

**NO-GO untuk publikasi final dan integrasi produksi.** Kuantitas 800 soal dan format dasar telah terverifikasi secara statis. Mutu akademik, kualitas pembahasan/distraktor, sumber, validasi psikometrik, serta integrasi aplikasi masih harus diselesaikan.

Dokumen ini tidak mengubah aplikasi, database, migration, Supabase, konfigurasi deployment, atau Production.


## 8. Pemeriksaan tambahan — format TKP dan kemiripan teks

Pemeriksaan tambahan dilakukan setelah audit struktur awal:

- Seluruh **200 butir TKP** berhasil dipindai. Setiap butir memiliki lima label opsi A–E.
- Pada 28 butir TKP format lama, seluruh peta skor yang terbaca memiliki lima label unik A–E dan nilai berada pada rentang 1–5.
- Pada 172 butir TKP pengayaan, format skor per opsi dan penanda respons dengan skor tertinggi tetap konsisten dengan skor maksimum.
- Tidak ditemukan anomali format pada 200 butir TKP dalam pemeriksaan ini. Hasil ini hanya memeriksa struktur dan konsistensi skor, bukan validitas psikometrik atau kesesuaian dengan bobot resmi seleksi.

Pemindaian kemiripan teks menemukan:
- **116 pembahasan SKB-85–200** menggunakan satu kalimat pembahasan generik yang sama.
- **TWK-49–200** memiliki delapan pola pembahasan yang masing-masing dipakai berulang (19 butir per pola).
- Pemindaian exact-match atas stem hanya berhasil mem-parsing 780 record dari berkas yang dipindai dan tidak menemukan stem identik pada record yang berhasil diparsing. Karena parser tidak menangkap seluruh 800 record, hasil ini **bukan** bukti bahwa seluruh bank bebas duplikasi semantik atau duplikasi redaksional.

### Implikasi dan tindak lanjut

1. TKP lolos pemeriksaan format skor dasar; tetap wajib dilakukan review akademik atas skenario, gradasi skor, alasan tiap opsi, dan kesesuaian kebijakan tahun seleksi.
2. Pembahasan TWK dan SKB yang berulang wajib ditulis ulang secara spesifik terhadap konsep/kasus tiap soal sebelum publikasi.
3. Jalankan pemeriksaan duplikasi dengan parser yang memahami seluruh variasi format heading, lalu lakukan review kemiripan semantik secara terpisah.
4. Jangan mengubah status bank menjadi siap publikasi hanya berdasarkan hasil pemeriksaan statis ini.


## 9. Pemindaian ulang lengkap 800 stem dan pola distraktor

Parser diperbaiki agar mengenali variasi heading pada seluruh 13 dokumen. Hasil pemindaian ulang:

- **800 record berhasil diparsing**.
- Seluruh rentang TWK-01–200, TIU-01–200, TKP-01–200, dan SKB-01–200 ditemukan.
- Tidak ditemukan ID ganda.
- Tidak ditemukan stem yang identik secara persis setelah normalisasi spasi dan kapitalisasi.
- Hasil exact-match tersebut tidak menggantikan pemeriksaan kemiripan semantik.

Temuan tambahan yang berdampak pada mutu:

1. Pada **152 soal TWK-49–200**, lima kalimat opsi yang sama dipakai berulang dengan urutan huruf yang dirotasi. Ini membuat distraktor mudah dikenali setelah peserta melihat beberapa soal dan mengurangi variasi pengukuran.
2. Pada pengayaan SKB, beberapa pola distraktor yang sama berulang dalam kelompok soal berbeda. Contohnya pola “mengikuti permintaan auditi”, “menyimpulkan tanpa verifikasi tambahan”, dan “mengubah simpulan agar sesuai harapan pimpinan”.
3. Temuan ini bukan sekadar masalah pembahasan. Repetisi opsi dapat menurunkan kualitas bank soal dan memungkinkan peserta menebak berdasarkan pola, bukan kompetensi.

### Keputusan editorial yang diperbarui

- TWK-49–200 perlu revisi opsi A–E, bukan hanya revisi pembahasan.
- SKB-85–200 perlu revisi distraktor dan pembahasan per butir.
- TIU dan TKP tetap membutuhkan review substansi dan psikometrik meskipun tidak ditemukan stem identik.
- Status seluruh bank tetap **NO-GO untuk publikasi** sampai revisi dan review independen selesai.
