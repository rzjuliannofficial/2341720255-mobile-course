# Release Report: Kandidat Beta `1.2.0+14`

## 1. Identitas Kandidat Rilis

| Atribut | Nilai |
| :--- | :--- |
| **Versi / Build Number** | `1.2.0+14` (Git Tag target: `v1.2.0`) |
| **Modul** | `_14_week_14_deployment_monitoring` |
| **Track Distribusi Target** | Google Play Internal Testing / Firebase App Distribution (privat) |
| **Mode Verifikasi Lokal** | Headless Flutter Tester + `LocalCrashReporter` + `LocalAnalyticsTracker` |
| **Gerbang Kualitas CI** | `dart format` (`0 changed`), `flutter analyze --fatal-infos` (`No issues found!`), `flutter test --coverage` (`44/44 passed`, LCOV `83.7%`) |

---

## 2. Catatan Perubahan & Batasan Distribusi

### Perubahan Utama pada `1.2.0+14`
1. Penambahan `TelemetrySanitizer` untuk menyamarkan token Bearer/JWT, API key, email, nomor HP, dan NIK 16 digit sebelum data masuk ke log crash maupun parameter Analytics.
2. Pemasangan global error handler `FlutterError.onError` dan `PlatformDispatcher.instance.onError` di `lib/main.dart` sebelum `runApp()`.
3. Pemisahan kontrak `CrashReporter` dan `AnalyticsTracker` agar implementasi Firebase Crashlytics & Analytics pada perangkat fisik dapat dipasang tanpa mengubah kode UI/domain.
4. Penambahan event Analytics non-sensitif `beta_feedback_sent` (`screen_name`, `app_version`, `release_track`).

### Keterbatasan Lingkungan & Demonstrasi Alternatif (Transparan)
- Akun Google Play Console berbayar dan proyek Firebase Android aktif tidak tersedia pada lingkungan praktikum lokal/offline ini.
- Sebagai alternatif yang sah dan dapat diverifikasi:
  - Seluruh jalur penanganan error (`FlutterError.onError`, `PlatformDispatcher.instance.onError`), validasi nama event Analytics (`snake_case`, maks 40 karakter), dan penyamaran PII diverifikasi melalui `LocalCrashReporter`, `LocalAnalyticsTracker`, unit test, dan widget test interaktif.
  - Tidak ada tangkapan layar palsu dashboard Play Console atau Firebase Console yang dibuat.
  - Konfigurasi produksi (`flutter pub add firebase_crashlytics firebase_analytics`, `flutterfire configure`, serta unggah AAB `build/app/outputs/bundle/release/app-release.aab` ke Internal Testing) telah disiapkan pada desain port `CrashReporter`/`AnalyticsTracker` agar siap dihubungkan ketika kredensial proyek tersedia.

---

## 3. Hasil Uji & Temuan Beta

| ID | Skenario Uji | Hasil Aktual | Dampak | Status |
| :--- | :--- | :--- | :--- | :--- |
| **REL-01** | Trigger event `beta_feedback_sent` dengan parameter `screen_name`, `app_version`, `email`, `token` | Kunci `email` dan `token` otomatis dibuang; hanya parameter non-sensitif yang tercatat | Mencegah kebocoran PII ke Analytics | **Lulus** |
| **REL-02** | Trigger non-fatal error memuat `Bearer secret_demo_12345` | Laporan tercatat sebagai `NON-FATAL` dengan pesan `Bearer [REDACTED_TOKEN]` | Mencegah kredensial masuk ke stack/log crash | **Lulus** |
| **REL-03** | Simulasi `FlutterErrorDetails` fatal dengan email pengguna | Tercatat sebagai `FATAL` dengan `[REDACTED_EMAIL]` dan versi `1.2.0+14` | Memastikan crash sinkron tertangkap beserta versi rilis | **Lulus** |
| **REL-04** | Regresi fitur inti (Catatan, Pengumuman SWR, Asisten AI, Audit) | 44/44 unit & widget test lulus, LCOV `1427/1705` (`83.7%`) | Tidak ada regresi fungsional | **Lulus** |

---

## 4. Penggunaan AI untuk Triage Log & Verifikasi

### Konteks Log Tersamar yang Dikirim ke AI
```text
[NON-FATAL] CR-001 (v1.2.0+14): beta_telemetry_verification: Bad state: Simulasi non-fatal beta check (token Bearer [REDACTED_TOKEN])
Stack: #0 MonitoringNotifier.triggerNonFatalTestError (package:_14_week_14_deployment_monitoring/core/monitoring/monitoring_providers.dart:73)
```
- **Data yang dihapus sebelum analisis AI:** token autentikasi, email pengguna, nomor telepon, NIK, dan URL internal.
- **Verifikasi Saran AI:** Hipotesis dari AI diverifikasi langsung terhadap kode sumber `monitoring_providers.dart` dan diuji ulang melalui `test/unit/monitoring_test.dart` serta `test/widget/announcements_and_ai_widget_test.dart` (tidak langsung dipercaya tanpa bukti tes).

---

## 5. Keputusan Rilis (Go / Hold) & Langkah Berikutnya

- **Keputusan untuk Track Internal Testing:** **LANJUT (GO untuk uji internal terbatas)** pada kandidat `1.2.0+14` setelah konfigurasi Firebase & signing keystore diaktifkan pada runner rilis.
- **Keputusan untuk Produksi Publik:** **TAHAN (HOLD)** sampai:
  1. Verifikasi build AAB bertanda tangan pada minimal 2 perangkat Android fisik.
  2. Pengujian pengiriman event & non-fatal error nyata ke dashboard Firebase Crashlytics & Analytics.
  3. Audit keamanan OWASP Mobile Top 10 dan hardening rilis (`--obfuscate`, certificate pinning, secure token lifecycle) pada Minggu 15 selesai.
