# Roadmap Pengembangan

Status dan rencana pengembangan LifeMora. Dokumen ini akan diperbarui seiring progres.

> Catatan: "roadmap" di sini berarti rencana pengembangan aplikasi itu sendiri — berbeda dengan fitur "Roadmap" di dalam aplikasi (mind map untuk pengguna).

## Status Saat Ini

🚧 **Tahap: Implementasi.** Log Aktivitas, Roadmap, Jadwal inti, dan Beranda sudah ada. Backup (.lfmr), Share CSV/XLSX, timer dari node, dan ringkasan waktu per node sudah ada. Sisa: toggle bulanan/event tanggal di Jadwal, Share visual (gambar/PDF), dan polish rilis.

## Tahapan Pengembangan

### Fase 0 — Dokumentasi (saat ini)
- [x] Menentukan nama aplikasi, package ID, lisensi
- [x] Merancang skema database
- [x] Menulis dokumentasi awal (README, LICENSE, docs/)
- [ ] Review akhir dokumentasi sebelum mulai coding

### Fase 1 — Fondasi
- [ ] Skeleton project Flutter (struktur folder sesuai `architecture.md`)
- [ ] Setup Drift database sesuai `data-model.md`
- [ ] Tema dasar aplikasi (warna, tipografi)
- [ ] Workflow GitHub Actions dasar (build APK dari branch `main`)

### Fase 2 — Log Aktivitas (Timer)
- [x] UI mulai/selesai aktivitas (tanpa popup, judul menempel langsung di kartu, default "Aktivitas N")
- [x] Riwayat log aktivitas (kartu visual dikelompokkan per hari: Hari ini/Kemarin/tanggal)
- [x] Lap/checkpoint opsional di dalam satu sesi (tabel `activity_log_laps`)
- [x] Aturan satu sesi aktif dalam satu waktu (dijaga di level repository)
- [x] Durasi berbasis timestamp (tahan ditutup/dibuka ulang aplikasi)
- [ ] Logika pencocokan otomatis judul ke roadmap + dialog konfirmasi (fungsi `findRoadmapTitleMatch` sudah ada di repository, UI dialog konfirmasi akan disambungkan begitu Fase 3/Roadmap punya node nyata untuk dicocokkan)
- [ ] Opsi pengaturan latar belakang/pengecualian penghemat baterai (opsional, belum diimplementasi)

### Fase 3 — Roadmap (Mind Map)
- [x] Kanvas freeform dengan drag & drop node (InteractiveViewer + GestureDetector kustom)
- [x] Garis koneksi antar node (many-to-many) via drag dari handle di pojok node, ala n8n
- [x] Tombol mulai/stop timer langsung dari node (detail node & Editor Node), dan ringkasan total waktu + jumlah sesi per node
- [x] Dua cara membuat node baru: Editor Node (tombol mengambang), dan long-press di area kosong kanvas
- [x] Kanvas 10.000 x 10.000 dengan grid & bingkai batas jelas; node tidak bisa keluar dari kanvas (mentok di tepi)
- [x] Editor Node: overlay daftar vertikal (edit nama, status, deskripsi, warna, hapus, lihat di kanvas)
- [x] Edit node (judul, deskripsi, warna, status) & hapus node, lewat dialog detail
- [x] Hapus koneksi lewat tap garis (terpisah dari alur hapus node)
- [x] Dialog konfirmasi pencocokan judul log ↔ node roadmap, disambungkan ke StartSessionCard (lihat docs/decisions.md bagian "Log Aktivitas")
- [ ] Mulai timer langsung dari sebuah node roadmap (tombol pintas di NodeDetailDialog) -- belum ada, saat ini pengaitan hanya terjadi lewat pencocokan judul otomatis

### Beranda
- [x] Layar ringkasan: sesi berjalan, fokus hari ini, tugas terbuka, jadwal hari ini, progres roadmap, aktivitas terbaru

### Fase 4 — Jadwal
- [x] Tampilan slot mingguan (per hari)
- [x] Checklist di dalam slot; item yang dicentang masuk arsip "Selesai" dan bisa dikembalikan dengan uncentang
- [x] Mulai/stop log aktivitas langsung dari slot jadwal
- [ ] Toggle tampilan bulanan/mingguan
- [ ] (Opsional) Event tanggal spesifik non-berulang

### Fase 5 — Bagikan (Share)
- [x] Export tabel yang enak dibaca manusia ke CSV (satu file per data, pemisah ; atau ,) dan XLSX (satu workbook, satu sheet per data): Roadmap, Jadwal, Log Aktivitas, Waktu per Node
- [ ] Export roadmap ke gambar (PNG) — ditunda sampai fitur sudah robust
- [ ] Export jadwal ke gambar/dokumen (PNG/PDF) — ditunda sampai fitur sudah robust
- [ ] (Opsional) Export ke Markdown/HTML

### Fase 6 — Backup & Keamanan
- [x] Export/import data tanpa password (file `.lfmr`, dikompres gzip)
- [x] Export/import data dengan enkripsi password (AES-256-GCM + PBKDF2)
- [x] Alur recovery code (dual-lock): kode 25 karakter ditampilkan sekali saat backup, harus dikonfirmasi tersimpan

### Fase 7 — Polish & Rilis
- [ ] Tema/warna/animasi tambahan untuk roadmap
- [x] Icon aplikasi (dibuat manual, sumber SVG di assets/icon/)
- [ ] Splash screen
- [ ] Rilis resmi pertama (tag `v1.0.0`)
- [ ] Link download di README

## Di Luar Cakupan (untuk saat ini)

Hal-hal berikut secara sadar **tidak** dikerjakan di tahap awal, bisa dipertimbangkan lagi nanti:

- Live-share online (link yang otomatis ter-update) — digantikan fitur export gambar/dokumen karena tidak ingin bergantung pada server/domain sendiri untuk data pengguna
- Platform selain Android (iOS, Desktop, Web) — arsitektur sudah disiapkan ramah ekspansi, tapi implementasi menyusul setelah versi Android stabil
