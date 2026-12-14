# Laporan Praktikum Minggu 13: CI/CD & Automation

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 13 - CI/CD Pipeline & Automated Build         |

---

## Ringkasan Arsitektur Pipeline CI/CD

Modul Minggu 13 mengotomatiskan seluruh pemeriksaan kualitas dan pembangunan artefak Android melalui GitHub Actions agar setiap perubahan pada branch `main` maupun `pull_request` terverifikasi secara konsisten dan dapat direproduksi.

| Komponen Pipeline | Implementasi | Tujuan & Manfaat |
| :--- | :--- | :--- |
| **Trigger & Concurrency** | `push` (`main`), `pull_request` (`main`), `workflow_dispatch`, `cancel-in-progress: true` | Menjalankan verifikasi otomatis sebelum merge dan membatalkan run lama pada ref yang sama. |
| **Least Privilege** | `permissions: contents: read` | Membatasi izin runner hanya untuk membaca kode sumber tanpa izin tulis yang tidak perlu. |
| **Quality Gates** | `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, `flutter test --coverage` | Menolak perubahan yang melanggar format, memunculkan warning/info, atau gagal tes. |
| **Build & Artifacts** | `flutter build apk --release`, `flutter build appbundle --release`, `actions/upload-artifact@v4` | Menghasilkan APK untuk uji internal dan AAB untuk alur distribusi Google Play dengan retensi 7 hari. |
| **Build Metadata & SemVer** | [app_build_config.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_13_week_13_ci_cd_automation/lib/core/config/app_build_config.dart) (`1.1.0+13`) | Memisahkan konfigurasi publik (`--dart-define`) dari rahasia serta memvalidasi format Semantic Versioning. |

---

## Praktikum 1: Workflow CI Flutter (Format, Analyze, Test & Coverage)

### 1. Deskripsi Praktikum

- Menambahkan berkas workflow utama di [.github/workflows/flutter-ci.yml](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/.github/workflows/flutter-ci.yml) serta mendaftarkan modul `_13_week_13_ci_cd_automation` pada matriks [.github/workflows/ci.yml](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/.github/workflows/ci.yml).
- Menjalankan seluruh gerbang kualitas secara lokal terlebih dahulu agar konsisten dengan runner `ubuntu-latest`:
  1. `flutter pub get`
  2. `dart format --output=none --set-exit-if-changed .` (59 berkas, `0 changed`)
  3. `flutter analyze --fatal-infos` (`No issues found!`)
  4. `flutter test --coverage` (**40 / 40 tests passed**, cakupan baris `1331 / 1578` = **84.3%** pada 43 berkas `lib/`)

### 2. Bukti Screenshot (Dashboard CI/CD & Gerbang Lokal)

![Praktikum 1 - Dashboard CI/CD, SemVer & Higiene Secret](screenshots/01_cicd_audit_dashboard.png)

---

## Praktikum 2: Build Artefak Android (APK & AAB) dan Upload Artifact

### 1. Deskripsi Praktikum

- Menambahkan langkah build rilis setelah seluruh pemeriksaan lulus di job `test-and-build` pada [.github/workflows/flutter-ci.yml](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/.github/workflows/flutter-ci.yml):
  - `flutter build apk --release --dart-define=APP_ENV=ci --dart-define=APP_VERSION=1.1.0+13 --dart-define=GIT_SHA=${{ github.sha }}`
  - `flutter build appbundle --release --dart-define=APP_ENV=ci --dart-define=APP_VERSION=1.1.0+13 --dart-define=GIT_SHA=${{ github.sha }}`
- Mengunggah kedua artefak melalui `actions/upload-artifact@v4` dengan nama `android-builds`, `if-no-files-found: error`, dan `retention-days: 7`:
  - `build/app/outputs/flutter-apk/app-release.apk` (untuk instalasi dan uji internal)
  - `build/app/outputs/bundle/release/app-release.aab` (format distribusi Google Play)
- Catatan: Build CI yang berhasil belum otomatis siap dipublikasikan ke produksi karena penandatanganan rilis (signing keystore), izin aplikasi, dan pengujian pada perangkat fisik tetap memerlukan tinjauan manual.

### 2. Bukti Screenshot (Konfigurasi Pipeline & Artefak)

![Praktikum 2 - Verifikasi Workflow GitHub Actions & Artefak APK/AAB](screenshots/02_ci_pipeline_workflow.png)

---

## Praktikum 3: Semantic Versioning, Secrets & Risiko Keamanan Pipeline

### 1. Strategi Versioning

- Versi aktif di `pubspec.yaml`: **`1.1.0+13`** (`versionName = 1.1.0`, `buildNumber = 13`, tag Git `v1.1.0`).
- Kandidat versi berikutnya (dihitung otomatis oleh `SemVer.nextPatch()` / `nextMinor()` di [app_build_config.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_13_week_13_ci_cd_automation/lib/core/config/app_build_config.dart)):
  - Perbaikan bug (patch): **`1.1.1+14`** (tag `v1.1.1`)
  - Fitur baru kompatibel (minor, Minggu 14): **`1.2.0+14`** (tag `v1.2.0`)
- Nomor build (`+N`) selalu naik secara monoton untuk setiap unggahan rilis baru.

### 2. Batasan Secrets & Risiko Keamanan yang Masih Perlu Ditangani

| Risiko / Area | Status Saat Ini | Mitigasi & Tindak Lanjut |
| :--- | :--- | :--- |
| **Nilai `--dart-define` bukan rahasia** | Hanya dipakai untuk `APP_ENV`, `APP_VERSION`, `GIT_SHA`, dan `API_BASE_URL` (HTTPS publik). | Dilarang menyisipkan API key privat, password, atau token ke `--dart-define` karena ikut terkompilasi ke biner klien. |
| **Signing Keystore Produksi** | Belum diinjeksikan pada workflow PR (`flutter-ci.yml`). | Simpan keystore & password di GitHub Actions Secrets khusus workflow rilis terbatas pada tag terlindungi (`v*`), bukan pada workflow PR. |
| **Fork Pull Request Isolation** | `permissions: contents: read` aktif; PR dari fork tidak menerima akses secrets. | Pertahankan pemisahan antara workflow verifikasi PR dan workflow rilis bertanda tangan. |
| **Dependensi Rantai Pasok** | `pubspec.lock` dikunci secara lokal; audit dependensi belum menjadi job terpisah. | Ditindaklanjuti pada Minggu 15 melalui audit dependensi (`flutter pub outdated`) dan hardening rilis (`--obfuscate`). |

---

## Testing & Quality Assurance

Pengujian mencakup 40 kasus uji otomatis (unit test, fake repository, SQLite in-memory, headless Riverpod, regression guard, dan widget test) termasuk 4 unit test baru pada [build_config_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_13_week_13_ci_cd_automation/test/unit/build_config_test.dart):

- `SemVer.parse`: validasi format `major.minor.patch+build`, penolakan format rusak/build `<= 0`, serta perhitungan `nextPatch()` dan `nextMinor()`.
- `AppBuildConfig.fromEnvironment`: verifikasi default aman serta penolakan URL HTTP cleartext maupun kredensial tertanam di URI.
- `AuditPage` widget test: memverifikasi tampilan versi `1.1.0+13`, tag `v1.1.0`, tahapan pipeline, dan status higiene secret.

![Hasil Eksekusi 40 Unit & Widget Test serta LCOV 84.3%](screenshots/03_test_and_coverage_passed.png)

---

## Refleksi & Analisis Mandiri

1. **Masalah apa yang ditemukan otomatis sebelum perubahan di-merge?**
   Ketidaksesuaian format kode Dart (`dart format`), peringatan analisis statis termasuk level `info` (`flutter analyze --fatal-infos`), perubahan label tab/rute yang memutus widget test, serta regresi validasi domain atau kebocoran PII tertangkap otomatis sebelum merge.
2. **Informasi apa yang dibutuhkan untuk menyelidiki build yang gagal?**
   Hash commit (`GITHUB_SHA`), nama step yang gagal, log output lengkap (misalnya daftar berkas yang melanggar `dart format`, error kompilasi/lint, atau stack trace test), versi Flutter/Dart runner, serta kondisi cache/artefak pada run tersebut.
3. **Bagian mana yang masih memerlukan persetujuan atau pemeriksaan manual sebelum rilis?**
   Verifikasi fungsional pada perangkat fisik (khususnya perilaku native storage/jaringan), pengecekan signing keystore produksi, tinjauan izin Android/iOS, serta persetujuan catatan rilis sebelum promosi ke publik.
