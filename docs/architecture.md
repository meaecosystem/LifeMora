# Arsitektur

Dokumen ini menjelaskan stack teknologi, struktur folder, dan pola arsitektur yang dipakai di LifeMora.

## Stack Teknologi

| Bagian | Teknologi | Alasan |
|---|---|---|
| Framework | [Flutter](https://flutter.dev) | Satu basis kode, siap lintas platform (Android sekarang, bisa diperluas ke iOS/Desktop/Web nanti) |
| State management | [flutter_riverpod](https://riverpod.dev) | Testable, tidak bergantung `BuildContext`, cocok untuk arsitektur modular |
| Database lokal | [drift](https://drift.simonbinder.eu) (SQLite) | ORM type-safe dengan code generation, mendukung migrasi skema |
| Driver SQLite | `sqlite3_flutter_libs` | Binary SQLite native per platform |
| Kriptografi | [`cryptography`](https://pub.dev/packages/cryptography) | AES-256-GCM + PBKDF2 untuk backup terenkripsi, lihat [`decisions.md`](decisions.md) |
| CI/CD | GitHub Actions | Build APK/AAB otomatis, tanda tangan rilis, tanpa build lokal |

Referensi arsitektur awal diambil dari project Flutter sebelumnya milik tim (aplikasi pencatatan keuangan), dengan penyesuaian skema data untuk kebutuhan LifeMora.

## Struktur Folder

```
lib/
├── core/                   # Hal-hal lintas fitur
│   ├── constants/          # Konstanta aplikasi (warna default, durasi, dsb)
│   ├── database/           # Definisi tabel Drift, AppDatabase, migrasi
│   ├── theme/              # Tema warna, tipografi
│   └── utils/              # Helper umum (format waktu, matching string, dsb)
│
├── data/                   # Lapisan akses data
│   ├── models/             # Model data (jika dibutuhkan di luar hasil generate Drift)
│   ├── repositories/       # Repository per domain (roadmap, schedule, activity log)
│   └── backup/             # Serializer, crypto, dan repository khusus backup/export
│
└── presentation/           # Lapisan UI
    ├── providers/          # Riverpod providers (database, repository, theme, dll)
    ├── screens/             # Layar per fitur (roadmap/, schedule/, activity_log/, backup/)
    └── widgets/             # Widget yang dipakai lintas layar
```

Pola ini konsisten dengan pemisahan **core → data → presentation**, supaya tiap lapisan punya tanggung jawab jelas dan mudah diuji terpisah.

## Lapisan Backup (3 bagian terpisah)

Mengikuti pola yang sudah terbukti di project referensi:

1. **Serializer** — mengubah data database menjadi struktur JSON dan sebaliknya.
2. **Crypto** — mengenkripsi/mendekripsi payload (opsional, tergantung apakah user memilih backup dengan password atau tanpa).
3. **Repository** — mengorkestrasi alur lengkap (ambil data → serialize → enkripsi jika perlu → tulis file, dan sebaliknya saat impor).

Detail kriptografi ada di [`decisions.md`](decisions.md).

## CI/CD (GitHub Actions)

Build dilakukan sepenuhnya di GitHub Actions, bukan di mesin lokal:

- Push ke branch `main` → build APK/AAB dan update rilis "latest" (pre-release, untuk testing berkelanjutan)
- Push tag `v*` (misal `v1.0.0`) → build dan terbitkan sebagai rilis resmi
- Signing APK/AAB menggunakan keystore yang disimpan sebagai GitHub Secrets (tidak pernah masuk ke repo)

Detail workflow akan ditambahkan begitu tahap coding dimulai.
