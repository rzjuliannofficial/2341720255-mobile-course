# Laporan Praktikum Minggu 11: Optimasi Performa

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 11 - Performance Optimization & Profiling     |

---

## Praktikum 1: Baseline Profiling & Isolasi Rebuild Widget

### 1. Deskripsi Praktikum

- Melakukan audit bottleneck pada proyek Minggu 10 untuk menekan risiko frame drop di atas batas budget 16,67 ms (60 FPS) pada UI thread dan Raster thread.
- **Temuan Baseline (`performance-findings` terkonsolidasi)**:
  1. **Rebuild Berlebih & Tanpa Isolasi Repaint**: `NotesPage` dan `AuditPage` mengawasi seluruh objek provider sehingga perubahan state yang tidak relevan memicu rebuild pohon widget penuh.
  2. **Pemuatan Penuh 100% Baris SQLite Tanpa Paginasi**: `fetchNotes()` membaca seluruh tabel `notes` sekaligus tanpa `LIMIT/OFFSET` dan tanpa index `updated_at DESC`.
  3. **Request Pengumuman Tanpa Cache & Retry**: Setiap tab `Pengumuman` dibuka atau di-refresh, repository memanggil sumber jaringan tanpa menampilkan cache lokal lebih dulu.
- **Optimasi CPU/Build yang Diterapkan**:
  - Mengganti `ref.watch(provider)` penuh dengan `ref.watch(provider.select(...))` pada [notes_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/notes/presentation/pages/notes_page.dart) serta memakai tear-off method (`_toggleTheme`, `_refreshNotes`, `_resetSearch`).
  - Membungkus setiap item `NoteCard` dan `AnnouncementCard` dengan `RepaintBoundary` dan `ValueKey` agar hanya kartu yang berubah yang di-paint ulang.
  - Menyertakan [perf_metrics.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/core/performance/perf_metrics.dart) untuk mencatat jumlah rebuild halaman dan kartu secara nyata (`2x` rebuild halaman dan hanya `7x` build `NoteCard` untuk batch awal 20 item pada viewport).

### 2. Bukti Screenshot

![Praktikum 1 - Daftar Catatan Terpaginasi dengan RepaintBoundary](screenshots/01_notes_paginated_optimized.png)

---

## Praktikum 2: Paginasi SQLite, Infinite Scroll & Off-Isolate Compute

### 1. Deskripsi Praktikum

- Menambahkan index `idx_notes_updated_at ON notes(updated_at DESC)` pada [database_helper.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/notes/data/datasources/database_helper.dart).
- Menambahkan kontrak `fetchNotesPage({required int limit, required int offset})` pada [note_repository.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/notes/domain/repositories/note_repository.dart) dan implementasi SQL `limit: limit + 1` di [note_repository_impl.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/notes/data/repositories/note_repository_impl.dart) agar deteksi `hasMore` tidak membutuhkan query `COUNT(*)` terpisah.
- Mengonfigurasi `ScrollController` pada [notes_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/notes/presentation/pages/notes_page.dart) dengan `ScrollCacheExtent.pixels(400)` serta pemuatan otomatis batch berikutnya (`pageSize = 20`) saat mendekati `maxScrollExtent - 200`.
- Mengisolasi pemfilteran daftar besar (>= 200 item) ke background isolate menggunakan `compute()` pada [search_isolate_runner.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/core/performance/search_isolate_runner.dart) agar domain `SearchNotes` tetap pure Dart sekaligus bebas jank di UI thread.

### 2. Bukti Screenshot

![Praktikum 2 - Dashboard Telemetri Performa Runtime di Aplikasi](screenshots/03_perf_telemetry_dashboard.png)

---

## Praktikum 3: Stale-While-Revalidate Cache, Retry Dio & Audit Memori

### 1. Skenario 1: Stale-While-Revalidate (SWR) & Dio Retry Interceptor

- Menambahkan tabel SQLite `cached_announcements` melalui [announcements_local_cache.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/announcements/data/datasources/announcements_local_cache.dart).
- Mengimplementasikan stream `watchAnnouncements()` di [announcement_repository_impl.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/features/announcements/data/repositories/announcement_repository_impl.dart) dengan pola **Stale-While-Revalidate**:
  1. Segera memancarkan data cache lokal (`isFromCache: true`) agar layar langsung terisi.
  2. Memuat data terbaru di background, menyegarkan cache SQLite, dan memperbarui stream (`isFromCache: false`).
- Mengonfigurasi `createOptimizedDio` dan `RetryInterceptor` di [dio_client.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/core/network/dio_client.dart) dengan header `Accept-Encoding: gzip, deflate`, `connectTimeout` 10 detik, `receiveTimeout` 15 detik, dan retry eksponensial (1s, 2s, 5s) hingga 3 percobaan.
- **Bukti Screenshot**:

  ![Praktikum 3 - Daftar Pengumuman dengan SWR Cache](screenshots/02_announcements_swr_cached.png)

---

### 2. Skenario 2: Batas Memori ImageCache & Audit Kebocoran Controller

- Membatasi ukuran cache gambar pada [main.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/main.dart) (`PaintingBinding.instance.imageCache.maximumSizeBytes = 32 * 1024 * 1024` dan `maximumSize = 100`) untuk mencegah tekanan heap berlebih di perangkat ber-RAM kecil.
- Mengaudit dan memverifikasi pembuangan seluruh `ScrollController` dan `TextEditingController` pada `dispose()`, disertai pengujian push/pop berulang 5 kali pada `AddNoteDialog` di [performance_benchmark_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/test/performance_benchmark_test.dart).

---

### 3. Skenario 3: Verifikasi Benchmark Nyata (Before vs After)

- Catatan lingkungan uji: host pengujian Windows saat ini tidak memiliki toolchain Visual Studio C++ maupun emulator Android aktif untuk menjalankan `flutter run --profile` GPU Flame Chart; oleh karena itu seluruh pengukuran CPU, latensi SQLite, Isolate `compute()`, SWR cache, dan disposal controller diverifikasi secara kuantitatif dan deterministik menggunakan [performance_benchmark_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/test/performance_benchmark_test.dart).
- **Bukti Screenshot**:

  ![Praktikum 3 - Hasil Benchmark Before vs After, Analyze & Sterilitas](screenshots/04_benchmark_before_after.png)

---

## Laporan Performa Terkonsolidasi (`performance-report`)

### Ringkasan Hasil Pengukuran Teramati

| Aspek / Skenario Uji | Kondisi Sebelum Optimasi (Baseline) | Kondisi Sesudah Optimasi | Sumber Bukti Terukur |
| :--- | :--- | :--- | :--- |
| **Query Awal 1.000 Catatan SQLite** | `fetchNotes()` memuat seluruh 1.000 baris sekaligus: **70.248 us** (~70,25 ms) | `fetchNotesPage(limit: 20, offset: 0)` berindeks: **3.155 us** (~3,16 ms) | `performance_benchmark_test.dart` (`[BENCH]`) |
| **Pencarian 1.000 Catatan** | Eksekusi sinkron di main UI thread | Offload ke background Isolate via `compute()`: **8 ms** (`usedIsolate: true`) | `performance_benchmark_test.dart` (`[BENCH]`) |
| **Latensi Awal Pengumuman (SWR)** | Menunggu respons remote source: **91 ms** | Cache SQLite tampil seketika: **6 ms** (`isFromCache: true`) sebelum revalidate | `performance_benchmark_test.dart` (`[BENCH]`) |
| **Build Kartu Saat Render Awal (35 Item)** | Render penuh / tanpa batch | `NotesPage` hanya rebuild **2x** dan hanya **7** item `NoteCard` dibangun untuk viewport awal dari batch 20 | `PerfMetricsTracker` (`03_perf_telemetry_dashboard.png`) |
| **Ketahanan HTTP Sementara (503)** | Gagal langsung pada percobaan pertama | `RetryInterceptor` pulih otomatis pada percobaan ke-3 (`200 OK`) | `performance_benchmark_test.dart` |
| **Disposal Controller 5x Buka/Tutup** | Risiko leak controller jika tidak di-dispose | 5 siklus buka/tutup `AddNoteDialog` lulus tanpa error/leak | `performance_benchmark_test.dart` |

### Cara Menjalankan & Profiling

```bash
cd _11_week_11_performance_optimization
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test -r expanded
# Untuk profiling GPU/CPU di perangkat Android/Desktop yang terhubung:
# flutter run --profile
```

---

## Testing & Quality Assurance

Pengujian otomatis meliputi seluruh test sebelumnya ditambah benchmark performa nyata:

- [test/performance_benchmark_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/test/performance_benchmark_test.dart): Menguji perbandingan latensi `fetchNotes` 1.000 baris vs `fetchNotesPage(20)`, `executeSearchOffMainThread` memakai `compute()`, latensi SWR cache vs network refresh, recovery `RetryInterceptor`, dan 5x siklus disposal `AddNoteDialog`.
- [test/widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/test/widget_test.dart): Menguji infinite scroll paginasi `NotesPage` (20 item awal bertambah ke 35 saat digulir), stream SWR `AnnouncementsPage`, `AuditPage`, dan `ThemeModeNotifier`.

### Hasil Eksekusi Pengujian Otomatis

Seluruh 35 pengujian unit, benchmark, dan widget lulus 100% (`flutter test -r expanded`):

![Bukti Pengujian Otomatis Lulus](screenshots/test_passed.png)

---

## Jawaban Pertanyaan Refleksi

### 1. Optimasi mana yang memberikan dampak terbesar dan mengapa?

> **Jawaban:**
> Kombinasi **paginasi SQLite (`fetchNotesPage` 20 item dengan index `updated_at`)** dan **Stale-While-Revalidate cache** memberi dampak terbesar yang langsung terasa pengguna. Pengambilan awal 1.000 catatan turun dari 70,25 ms menjadi 3,16 ms karena hanya membaca 20 baris yang dibutuhkan viewport, sementara SWR menyajikan data pengumuman dari cache lokal dalam 6 ms tanpa menunggu 91 ms round-trip jaringan.

---

### 2. Bagaimana Anda memverifikasi bahwa optimasi benar-benar bekerja (bukan placebo)?

> **Jawaban:**
> Verifikasi dilakukan dengan pengukuran kuantitatif sebelum dan sesudah pada [performance_benchmark_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/test/performance_benchmark_test.dart) serta penghitung runtime [PerfMetricsTracker](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_11_week_11_performance_optimization/lib/core/performance/perf_metrics.dart): mencatat selisih waktu mikrodetik `fetchNotes` vs `fetchNotesPage`, milidetik `compute()` isolate, milidetik emisi pertama SWR `isFromCache` vs refresh remote, serta jumlah aktual build `NoteCard` (7 kali build untuk viewport dari 35 total item).

---

### 3. Trade-off apa yang Anda hadapi (misalnya kompleksitas kode vs performa)?

> **Jawaban:**
> Menerapkan paginasi cursor/offset dan Stale-While-Revalidate menambah kompleksitas state (`PaginatedNotesState` dengan `hasMore`/`isLoadingMore` dan sinkronisasi dua sumber pada `watchAnnouncements`), serta memerlukan penentuan ambang batas (`isolateThreshold = 200`) agar overhead serialisasi Isolate `compute()` tidak justru lebih lambat dari pencarian sinkron pada daftar berukuran kecil.

---

### 4. Kapan sebaiknya optimasi premature dihindari?

> **Jawaban:**
> Optimasi kompleks seperti custom isolate pool, manual caching berlapis, atau pemecahan widget ekstrem sebaiknya dihindari sebelum fitur berfungsi benar dan belum ada bukti bottleneck nyata dari profiling/benchmark. Fondasi yang sehat sejak awal cukup memakai `const`, `ListView.builder`, `dispose()` controller, serta `.select()` provider, baru dilanjutkan optimasi khusus di area yang terbukti melewati budget frame 16,67 ms.

---

## Referensi Pendukung

- [Slide Kuliah: Optimasi Performa](https://jti-polinema.github.io/flutter-codelab/11-minggu-11-performance-optimization/)
- [Flutter DevTools Overview](https://docs.flutter.dev/tools/devtools/overview)
- [Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices)
- [Flutter Rendering & Isolate Documentation](https://docs.flutter.dev/perf/isolates)
- [Dio HTTP Client & Interceptors](https://pub.dev/packages/dio)
