# Model Data

Dokumen ini berisi skema database lengkap untuk LifeMora. Implementasi aktual menggunakan [Drift](https://drift.simonbinder.eu) (ORM SQLite type-safe untuk Flutter), namun skema di bawah ditulis dalam bentuk netral agar mudah dibaca terlepas dari ORM-nya.

## Diagram Relasi (ringkas)

```
roadmap_nodes ──┬──< roadmap_connections >──┬── roadmap_nodes
                │        (many-to-many)      │
                │                            │
                └──────────< activity_logs >─┘
                                   │
schedule_slots ──< schedule_checklist_items    │
       │                                       │
       └───────────────< activity_logs >───────┘

calendar_events  (berdiri sendiri, tidak terhubung ke tabel lain)
```

---

## 1. `roadmap_nodes`

Satu node di peta roadmap (mind map freeform).

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `title` | text | Judul node. Dipakai juga untuk pencocokan otomatis dengan log aktivitas |
| `description` | text, nullable | Deskripsi/catatan tambahan |
| `pos_x` | real | Posisi horizontal node di kanvas |
| `pos_y` | real | Posisi vertikal node di kanvas |
| `color` | text, nullable | Kode warna (hex), untuk tema visual node |
| `status` | enum | `todo` / `in_progress` / `done` |
| `created_at` | datetime | |
| `updated_at` | datetime | |

## 2. `roadmap_connections`

Garis koneksi antar node. Bersifat **bebas many-to-many** — satu node bisa punya banyak koneksi ke node mana pun, tidak dibatasi hierarki parent-child.

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `from_node_id` | integer, FK → `roadmap_nodes.id` | |
| `to_node_id` | integer, FK → `roadmap_nodes.id` | |
| `label` | text, nullable | Teks opsional yang muncul di garis koneksi |
| `created_at` | datetime | |

## 3. `schedule_slots`

Slot jadwal yang berulang tiap minggu (misal "MTK" setiap hari Senin).

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `title` | text | Nama slot (misal "Matematika", "Informatika") |
| `day_of_week` | integer | 1 (Senin) – 7 (Minggu) |
| `start_time` | text/time | Jam mulai |
| `end_time` | text/time, nullable | Jam selesai (opsional) |
| `color` | text, nullable | Kode warna untuk tampilan jadwal |
| `created_at` | datetime | |

## 4. `schedule_checklist_items`

Checklist di dalam satu slot jadwal. **Bersifat append-only dan permanen** — lihat [`decisions.md`](decisions.md) untuk alasan di balik model ini.

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `slot_id` | integer, FK → `schedule_slots.id` | |
| `content` | text | Isi tugas/checklist (misal "hafalin rumus pecahan") |
| `is_done` | boolean | Default `false` |
| `created_at` | datetime | |
| `completed_at` | datetime, nullable | Diisi saat `is_done` diset `true` |

**Perilaku penting:**
- Item dengan `is_done = false` selalu ditampilkan di slot terkait sampai dicentang — tidak ada reset otomatis tiap minggu.
- Item dengan `is_done = true` dianggap selesai permanen (bisa disembunyikan dari tampilan aktif/dipindah ke riwayat, tapi datanya tetap tersimpan).
- Item baru bisa ditambahkan ke slot yang sama kapan saja, sehingga satu slot bisa punya campuran item selesai dan belum selesai dari waktu ke waktu yang berbeda.

## 5. `calendar_events`

Event untuk tanggal spesifik yang **tidak berulang** (berbeda dari `schedule_slots` yang berulang mingguan). Opsional — dipakai jika dibutuhkan jadwal non-rutin, misal "ulangan tanggal 15 Januari".

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `title` | text | |
| `date` | date | Tanggal spesifik (bukan hari-dalam-minggu) |
| `start_time` | text/time, nullable | |
| `end_time` | text/time, nullable | |
| `color` | text, nullable | |
| `created_at` | datetime | |

## 6. `activity_logs`

Catatan sesi aktivitas berbasis timer (mulai → selesai).

| Kolom | Tipe | Keterangan |
|---|---|---|
| `id` | integer, PK | |
| `title` | text | Judul aktivitas (diketik manual, atau diambil dari slot jadwal jika dimulai dari sana) |
| `started_at` | datetime | |
| `ended_at` | datetime, nullable | `null` berarti sesi masih berjalan |
| `linked_roadmap_node_id` | integer, FK → `roadmap_nodes.id`, nullable | Diisi jika log dikaitkan ke node roadmap (lihat alur pencocokan di bawah) |
| `linked_schedule_slot_id` | integer, FK → `schedule_slots.id`, nullable | Diisi otomatis jika log dimulai langsung dari slot jadwal |
| `created_at` | datetime | |

### Alur pencocokan otomatis ke roadmap

1. User mengetik judul aktivitas secara manual dan menekan "Mulai".
2. Sistem mencari `roadmap_nodes` yang judulnya cocok, menggunakan pencocokan **case-insensitive + trim spasi berlebih saja** (tanpa toleransi typo).
3. Jika ditemukan kecocokan, sistem menampilkan dialog konfirmasi ke user: *"Judul ini cocok dengan node roadmap '[judul]'. Kaitkan log ini dengannya?"*
4. Jika user setuju → `linked_roadmap_node_id` diisi. Jika tidak → log tetap dibuat tanpa keterkaitan.
5. Jika log dimulai langsung dari slot jadwal (bukan ketik manual), langkah di atas dilewati — `linked_schedule_slot_id` langsung diisi dan `title` diambil dari `schedule_slots.title`.

---

## Catatan Migrasi

Setiap perubahan skema di atas (menambah kolom, tabel baru, dsb.) harus disertai migrasi versi database (lihat pola `MigrationStrategy` di [`architecture.md`](architecture.md)), bukan menimpa skema lama secara langsung — supaya data pengguna yang sudah ada tidak hilang saat aplikasi diperbarui.
