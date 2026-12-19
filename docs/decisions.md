# Catatan Keputusan Desain

Dokumen ini mencatat keputusan-keputusan penting selama perancangan LifeMora, beserta alasannya, supaya tidak perlu dibahas ulang di kemudian hari dan tim (atau diri sendiri di masa depan) paham konteksnya.

## Nama & Identitas

- **Nama aplikasi: LifeMora.** Dipilih setelah pengecekan untuk memastikan tidak bentrok dengan nama aplikasi lain yang sudah ada di App Store/Play Store.
- **Package ID: `com.meaecosystem.lifemora`.**
- **Domain: `lifemora.meaecosystem.com`**, sebagai bagian dari brand MEA Ecosystem.
- **Lisensi: Proprietary (All Rights Reserved).** Karena LifeMora direncanakan menjadi produk nyata di bawah MEA Ecosystem, bukan proyek open source.

## Platform

- **Flutter dipilih** karena tujuannya lintas platform (minim perubahan kode untuk ekspansi ke platform lain di masa depan).
- **Target awal: Android saja.** Alasan: mempermudah proses debug dan validasi konsep di tahap awal, sebelum memperluas ke platform lain.
- **Build dilakukan di GitHub Actions**, bukan build lokal — konsisten dengan alur kerja proyek sebelumnya.

## Roadmap / Mind Map

- **Bentuk: Freeform/radial (bebas-tarik), bukan tree/hierarki kaku.** Terinspirasi dari visual alat seperti n8n — node bisa ditempatkan di mana saja di kanvas dan digeser bebas.
  - Alasan: membuka ruang untuk pengembangan lanjutan seperti tema, warna, dan animasi kustom tanpa terkunci oleh struktur tree yang kaku.
- **Koneksi antar node bersifat bebas (many-to-many), bukan parent-child tunggal.** Satu node bisa terhubung ke berapa pun node lain melalui garis koneksi.
  - Alasan: kebutuhan nyata bisa bermacam-macam (misal satu rencana besar bisa punya banyak dependency yang saling silang), sehingga model data tidak dibatasi hierarki satu-induk.

## Jadwal

- **Dua jenis jadwal didukung:**
  1. **Slot berulang mingguan** (seperti jadwal sekolah/kerja) — berulang tiap minggu berdasarkan hari (Senin–Minggu), punya checklist tugas di dalamnya.
  2. **Event tanggal spesifik** (opsional, untuk hal yang tidak berulang, misal "ulangan tanggal 15 Januari").
- **Checklist di dalam slot berulang bersifat append-only (bukan reset mingguan).**
  - Item checklist yang belum dicentang akan terus muncul di slot tersebut sampai dicentang (tidak hilang otomatis tiap minggu).
  - Item yang sudah dicentang tidak hilang: ia pindah ke arsip "Selesai" di slot yang sama dan bisa dikembalikan ke daftar aktif dengan mengunceklis. Tidak ada reset otomatis tiap minggu.
  - User bisa menambahkan item checklist baru ke slot yang sama kapan saja — sehingga satu slot (misal "MTK — Senin") bisa punya tumpukan tugas yang terus bertambah seiring waktu, campuran antara yang sudah selesai (hilang dari tampilan aktif) dan yang masih berjalan.
  - Alasan: merepresentasikan kenyataan bahwa target belajar/kerja di satu mata pelajaran/slot berubah dari minggu ke minggu, bukan tugas tetap yang sama persis diulang terus.
- **Slot jadwal bisa langsung dipakai untuk memulai/menghentikan log aktivitas (timer)** — jadwal dan log aktivitas dianggap satu kesatuan yang terhubung, bukan dua fitur terpisah yang kebetulan mirip.
- **Tampilan jadwal fleksibel**: bisa dilihat dalam mode bulanan maupun mingguan, tergantung preferensi user saat itu.

## Log Aktivitas

- **Model timer sederhana**: klik mulai → klik selesai, mencatat durasi aktual.
- **Pencocokan otomatis ke roadmap**: jika judul aktivitas yang diketik manual cocok dengan judul salah satu node roadmap, sistem akan menawarkan (bukan memaksa) untuk mengaitkan log tersebut ke node roadmap yang bersangkutan.
  - **Aturan pencocokan: case-insensitive + trim spasi berlebih SAJA.** Contoh: "Belajar", "belajar", dan " belajar " dianggap sama. Namun "Belajar" dan "Beajar" dianggap **berbeda** — tidak ada toleransi terhadap kesalahan ketik (typo) atau kemiripan sebagian kata.
  - Alasan memilih pencocokan ketat (bukan fuzzy matching penuh): menjaga agar pengaitan data tetap dapat diprediksi dan tidak keliru mengaitkan dua hal yang sebenarnya berbeda hanya karena terdengar mirip.
  - **Konfirmasi wajib**: sistem selalu bertanya ke user sebelum benar-benar mengaitkan log ke node roadmap — tidak pernah mengaitkan secara otomatis tanpa persetujuan, untuk menghindari pengait­an yang tidak diinginkan.
- **Independen secara default**: log aktivitas bisa dibuat kapan saja dengan judul bebas, tanpa harus berasal dari roadmap maupun jadwal.

## Bagikan (Share) vs Backup

Dua fitur ini sengaja dipisahkan karena tujuannya berbeda:

- **Bagikan (Share)**: untuk menunjukkan roadmap/jadwal ke orang lain secara sekali-kirim. Hasilnya berupa file gambar atau dokumen biasa (PNG, PDF, HTML, atau Markdown) yang bisa dibuka siapa pun tanpa perlu menginstal aplikasi apa pun.
  - **Keputusan eksplisit**: tidak dibangun sebagai live-share online (misalnya lewat server/cloud sendiri), karena LifeMora sengaja dirancang tanpa bergantung pada domain/server berbayar untuk menyimpan data pengguna. Trade-off yang diterima: hasil share bersifat snapshot (gambar/dokumen pada satu waktu), bukan tautan yang otomatis ter-update.
- **Backup**: untuk menyimpan/memindahkan seluruh data aplikasi secara utuh (semua roadmap, jadwal, dan log). Formatnya adalah file data (bukan gambar/dokumen untuk dibaca manusia), dengan dua mode:
  - Tanpa password (langsung bisa dibuka ulang oleh aplikasi).
  - Dengan password, terenkripsi secara kriptografis (lihat bagian di bawah).

## Kriptografi Backup

Mengadopsi pola yang sama dari proyek referensi sebelumnya, karena sudah terbukti solid dan di-review:

- **Algoritma enkripsi data: AES-256-GCM.**
- **Derivasi kunci dari password: PBKDF2-HMAC-SHA256** dengan jumlah iterasi tinggi (210.000), agar tahan terhadap serangan brute-force.
- **Pola "dual-lock"** (terinspirasi dari pendekatan backup terenkripsi WhatsApp): sebuah kunci data acak digunakan untuk mengenkripsi data sebenarnya. Kunci data ini kemudian dikunci dua kali secara independen — sekali oleh kunci turunan dari password pengguna, sekali lagi oleh kunci turunan dari kode pemulihan (recovery code) yang digenerate otomatis.
  - Jika password lupa tapi recovery code masih ada (atau sebaliknya), data tetap bisa dipulihkan.
  - Jika keduanya hilang, data **tidak bisa dipulihkan oleh siapa pun**, termasuk pengembang (zero-knowledge) — ini konsekuensi yang disengaja demi keamanan penuh data pengguna.

### Format file `.lfmr` (diimplementasikan)

- Awal file: `LFMR` + versi format (1 byte) + mode (1 byte: 0 = tanpa password, 1 = terenkripsi).
- Mode 0: sisanya JSON snapshot yang dikompres gzip.
- Mode 1: panjang header (4 byte) + header JSON + data (gzip, lalu AES-256-GCM). Header memuat parameter KDF (PBKDF2-HMAC-SHA256, 210.000 iterasi), salt dan kunci data yang terbungkus untuk password dan untuk kode pemulihan. Header ikut diautentikasi (AAD), jadi perubahan pada file terdeteksi.
- Kode pemulihan: 25 karakter alfabet Crockford base32 (125 bit), dikelompokkan 5x5. Dibuat BARU untuk setiap backup terenkripsi, ditampilkan sekali, dan tidak pernah disimpan aplikasi. User harus mencentang bahwa kode sudah disimpan sebelum file ditulis.
- Password minimal 8 karakter. Salah password/kode dan file rusak dibedakan pesannya.
- Memulihkan MENGGANTI seluruh data, dalam satu transaksi (gagal = data lama utuh), setelah user melihat ringkasan isi backup dan mengonfirmasi.
- Derivasi kunci berjalan di isolate terpisah supaya UI tidak macet.

### Share tahap awal

- Hanya CSV dan XLSX yang enak dibaca manusia (header Indonesia, status berupa kata, tanggal `yyyy-MM-dd HH:mm`). CSV memakai BOM UTF-8, pemisah `;` secara default (Excel lokal Indonesia) dan bisa diganti `,`. Teks yang diawali `= + - @` diberi apostrof agar tidak dieksekusi sebagai formula.
- Share bukan backup dan tidak bisa diimpor kembali. Desain visual (gambar/PDF) menyusul setelah fitur robust.

## Alur Pengiriman Progres

- Karena akses langsung ke repository GitHub belum tersedia di sisi asisten, setiap progres dikirim sebagai **file zip berisi hanya berkas yang baru dibuat atau diubah** (bukan seluruh proyek diulang setiap kali), supaya proses unduh dan unggah manual ke GitHub tetap cepat dan ringan.
