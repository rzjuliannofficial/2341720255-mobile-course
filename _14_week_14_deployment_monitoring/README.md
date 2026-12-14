# Laporan Praktikum Minggu 14: Deployment & Monitoring

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 14 - Deployment, Release Management & Monitoring |

---

## Ringkasan Arsitektur Deployment & Observabilitas

Modul Minggu 14 melanjutkan pipeline CI/CD Minggu 13 dengan menambahkan kesiapan rilis beta (`1.2.0+14`), pemantauan crash global, pencatatan event Analytics non-sensitif, penyamaran PII otomatis, serta laporan keputusan rilis di [docs/release-report.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/docs/release-report.md).

| Komponen | Lokasi Berkas | Tanggung Jawab |
| :--- | :--- | :--- |
| **Telemetry Sanitizer** | [telemetry_sanitizer.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/core/monitoring/telemetry_sanitizer.dart) | Menyamarkan Bearer/JWT, API key, email, HP, NIK, dan membuang key sensitif pada parameter Analytics. |
| **Crash Reporter Port** | [crash_reporter.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/core/monitoring/crash_reporter.dart) | Abstraksi `CrashReporter` (`recordError`, `recordFlutterFatalError`) dengan implementasi `LocalCrashReporter` terinjeksi `AppClock`. |
| **Analytics Tracker Port** | [analytics_tracker.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/core/monitoring/analytics_tracker.dart) | Abstraksi `AnalyticsTracker` dengan validasi nama event `snake_case` (maks 40 karakter) dan sanitasi parameter. |
| **Global Error Bootstrap** | [main.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/main.dart) | Memasang `FlutterError.onError` dan `PlatformDispatcher.instance.onError` sebelum `runApp()` tanpa `runZonedGuarded`. |
| **Release Report** | [docs/release-report.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/docs/release-report.md) | Bukti uji kandidat `1.2.0+14`, keterbatasan akses layanan, triage log AI tersamar, dan keputusan Go/Hold. |

---

## Praktikum 1: Kandidat Rilis Beta (`1.2.0+14`) & Track Pengujian

### 1. Deskripsi Praktikum

- Menaikkan versi pada `pubspec.yaml` dan default `AppBuildConfig` dari `1.1.0+13` menjadi **`1.2.0+14`** (`versionName = 1.2.0`, `buildNumber = 14`, tag `v1.2.0`).
- Menjalankan seluruh gerbang pra-rilis (`flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test --coverage`) sebelum menyiapkan build AAB (`build/app/outputs/bundle/release/app-release.aab`).
- Mendokumentasikan alur distribusi privat (Google Play Internal Testing / alternatif Firebase App Distribution) beserta keterbatasan akses layanan secara transparan pada [docs/release-report.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/docs/release-report.md).

---

## Praktikum 2: Crash Reporting Global & Event Analytics Non-Sensitif

### 1. Deskripsi Praktikum

- Memasang penanganan error global pada [main.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/main.dart) segera setelah `WidgetsFlutterBinding.ensureInitialized()`:
  - `FlutterError.onError = crashReporter.recordFlutterFatalError;`
  - `PlatformDispatcher.instance.onError = (error, stack) { crashReporter.recordError(error, stack, fatal: true); return true; };`
- Menyediakan konsol verifikasi telemetri pada tab **Monitoring** ([audit_widgets.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/lib/features/audit/presentation/widgets/audit_widgets.dart)) untuk memicu:
  1. Event Analytics non-sensitif `beta_feedback_sent` (`{'screen_name': 'monitoring', 'app_version': '1.2.0+14', 'release_track': 'internal_testing'}`).
  2. Laporan error non-fatal terkendali yang otomatis menyamarkan `Bearer secret_demo_12345` menjadi `Bearer [REDACTED_TOKEN]`.

### 2. Bukti Screenshot (Dashboard Monitoring & Konsol Telemetri)

![Praktikum 2 - Dashboard Deployment & Monitoring dengan Event Beta dan Non-Fatal Tersamar](screenshots/01_monitoring_dashboard_telemetry.png)

---

## Praktikum 3: Verifikasi Telemetri, Triage Log & Keputusan Rilis

### 1. Deskripsi & Hasil Pengujian Otomatis

- Menambahkan 4 unit test khusus telemetri pada [monitoring_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/test/unit/monitoring_test.dart) dan memperbarui widget test interaksi konsol pada [announcements_and_ai_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_14_week_14_deployment_monitoring/test/widget/announcements_and_ai_widget_test.dart).
- Hasil verifikasi akhir:
  - `dart format --output=none --set-exit-if-changed .`: 64 berkas (`0 changed`)
  - `flutter analyze --fatal-infos`: `No issues found!`
  - `flutter test --coverage`: **44 / 44 tests passed**, cakupan baris `1427 / 1705` (**83.7%** pada 47 berkas `lib/`)

![Praktikum 3 - Bukti 44 Test Lulus, Sanitasi Telemetri & LCOV 83.7%](screenshots/02_telemetry_and_tests_passed.png)

---

## Refleksi

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Tingkat crash-free session yang stabil pada build kandidat, nol crash fatal pada alur inti (tambah/cari/hapus catatan, muat pengumuman, asisten AI), verifikasi perangkat fisik lintas versi Android, serta hasil uji regresi otomatis yang seluruhnya hijau.
2. **Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
   Rilis ditahan (HOLD) atau di-rollback apabila muncul issue baru yang memblokir alur utama, terjadi penurunan crash-free rate, atau ditemukan kebocoran data sensitif pada log. Promosi dilanjutkan hanya setelah akar masalah direproduksi dengan stack trace, diperbaiki, dan diverifikasi pada nomor build baru.
3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Token autentikasi (access/refresh), API key, password, alamat email, nomor telepon, NIK/identitas kependudukan, isi catatan pribadi pengguna, dan URL privat yang membawa kredensial.
