# Laporan Praktikum Minggu 12: Pengujian dan Jaminan Kualitas

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 12 - Testing & Quality Assurance              |

---

## Strategi Pengujian Terstruktur (Test Pyramid & Behavior Matrix)

Pengujian aplikasi **Clean Architecture Notes & Asisten AI Kampus** dibagi ke dalam empat lapis utama menggunakan pola **Arrange-Act-Assert**, injeksi `FixedClock` deterministik, dan **Fake Repository** agar hasil test cepat, terisolasi dari jaringan nyata, dan tahan regresi:

| Lapisan Pengujian | Target & Cakupan Skenario | Ketergantungan Terisolasi | Berkas Uji |
| :--- | :--- | :--- | :--- |
| **Unit Test Domain & Core** | Validasi input kosong/spasi, batas tepat `100` vs `101` karakter, batas ID `<= 0`, filter/sort `SearchNotes`, kuota AI (`19` lolos vs `20` blok), redaksi PII (`NIK`, Telepon, Email, Key), `formatTimeAgo` | Pure Dart + `FixedClock` | [note_validation_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/note_validation_test.dart), [format_and_clock_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/format_and_clock_test.dart) |
| **Fake & SQLite Integration Data Test** | Propagasi `Failure` (error jaringan tidak pernah disenyapkan menjadi list kosong), SWR cache -> refresh stream, `LIMIT/OFFSET` pagination, `GeminiRemoteSource` HTTP `429`/`401`, cache hits AI | `sqflite_common_ffi` in-memory & `MockClient` + Fake remote | [fake_vs_sqlite_repository_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/fake_vs_sqlite_repository_test.dart) |
| **Headless Riverpod & Regression** | `ProviderContainer` untuk `NotesNotifier.loadMore`, `AnnouncementsNotifier` filter & error, `AiChatNotifier` + kuota, serta 3 kunci regresi permanen (`BUG-01..BUG-03`) | Fake Repository via `ProviderContainer` overrides | [providers_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/providers_test.dart), [regression_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/regression_test.dart) |
| **Widget & E2E Integration Test** | State `loading`/`empty`/`error`/`retry`, validasi form dialog, `Reset Pencarian`, dialog konfirmasi hapus, filter `AnnouncementsPage`, `ApiKeyDialog` & `AiAssistantPage`, hingga alur E2E lintas tab | `WidgetTester` + `Key` stabil + `IntegrationTestWidgetsFlutterBinding` | [notes_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/widget/notes_widget_test.dart), [announcements_and_ai_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/widget/announcements_and_ai_widget_test.dart), [app_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/integration_test/app_test.dart) |

---

## Praktikum 1: Unit Test, Edge Cases & Fake Repository

### 1. Deskripsi Praktikum

- Menyusun unit test berbasis `group()` untuk memisahkan pengujian aturan domain (`AddNote`, `DeleteNote`, `SearchNotes`, `SendAiPrompt`) serta utilitas tanggal/routing (`formatTimeAgo`, `normalizeRoute`, `parseIdFromPath`).
- Memisahkan akses data di belakang kontrak antarmuka ([note_repository.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/notes/domain/repositories/note_repository.dart), [announcement_repository.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/announcements/domain/repositories/announcement_repository.dart)) dan membuat Fake Repository serta SQLite in-memory untuk memverifikasi dua perilaku penting:
  1. Ketika `AnnouncementsRemoteSource` gagal dan cache lokal kosong, `AnnouncementRepositoryImpl` wajib memancarkan `NetworkFailure`/`ServerFailure` dan **tidak boleh** diam-diam mengubah kegagalan menjadi daftar kosong sukses (`[]`).
  2. Ketika `AiAssistantRepositoryImpl` menerima pertanyaan identik yang sudah tersimpan di tabel `ai_cache`, permintaan kedua langsung dilayani dari cache lokal tanpa memanggil HTTP endpoint kedua kali.
- Menjaga **3 regression guards** di [regression_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/regression_test.dart):
  - `BUG-01`: Query pencarian dengan spasi di awal/akhir dan huruf kapital campuran (`'   CLEAN   '`) tetap cocok terhadap judul/isi catatan.
  - `BUG-02`: Kegagalan server (503) tanpa cache tidak boleh tersamar sebagai respons sukses kosong.
  - `BUG-03`: Nomor telepon dan NIK 16 digit tidak pernah diteruskan mentah melewati `SendAiPrompt` menuju jaringan.

### 2. Bukti Screenshot (Dashboard QA & Strategy UI)

![Praktikum 1 - Dashboard Strategi QA, Telemetri & Isolasi Layer](screenshots/03_qa_audit_dashboard.png)

---

## Praktikum 2: Widget Test, Stabilitas Key & Temuan Overflow UI

### 1. Deskripsi Praktikum

- Menambahkan `Key` semantik yang stabil untuk elemen interaktif utama (`Key('delete-note-${note.id ?? 0}')` di [note_card.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/notes/presentation/widgets/note_card.dart), `Key('confirm-delete-button')` & `Key('retry-notes-button')` di [notes_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/notes/presentation/pages/notes_page.dart), dan `Key('retry-announcements-button')` di [announcements_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/announcements/presentation/pages/announcements_page.dart)).
- Memverifikasi state penuh antarmuka tanpa `Future.delayed` acak (memakai `Completer<void>` pada loading state dan override `aiStreamChunkDelayProvider` ke `Duration.zero`):
  - Input form kosong pada `AddNoteDialog` memicu pesan `'Judul tidak boleh kosong'`.
  - Pencarian yang tidak cocok memunculkan `EmptySearchState` dengan tombol `Reset Pencarian`.
  - Menghapus catatan membutuhkan konfirmasi eksplisit pada dialog `'Hapus Catatan?'`.
  - **Bug Nyata Tertangkap Widget Test (`ChatMessageBubble`)**: Saat menjalankan widget test `AiAssistantPage` dengan metrik font uji (`Ahem`), widget header `Row` di dalam [chat_message_bubble.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/lib/features/ai_assistant/presentation/widgets/chat_message_bubble.dart) mengalami `RenderFlex overflowed by 43 pixels on the right` di batas lebar `306 px` ketika label `'Asisten Kampus'` bersanding dengan badge `'Mode Offline Fallback'`. Perbaikan dilakukan dengan mengganti `Row` menjadi `Wrap(spacing: 8, runSpacing: 4)` agar responsif pada font uji maupun pembesaran teks aksesibilitas (`textScale`).

### 2. Bukti Screenshot (Interaksi Cari & Konfirmasi Hapus)

![Praktikum 2a - Pencarian Catatan Berdasarkan Kata Kunci QA](screenshots/01_e2e_add_and_search_note.png)

![Praktikum 2b - Dialog Konfirmasi Hapus Catatan](screenshots/02_delete_confirm_dialog.png)

---

## Praktikum 3: Integration Test End-to-End & Analisis Cakupan LCOV

### 1. Skenario Integration Test E2E

- Alur end-to-end penuh ditulis pada [integration_test/app_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/integration_test/app_test.dart) menggunakan `IntegrationTestWidgetsFlutterBinding.ensureInitialized()` dan memanggil `app.main()`:
  1. Menambah catatan `'E2E Integration Note W12'` via FAB dan form dialog.
  2. Mencari kata kunci yang cocok lalu query kosong, memulihkan lewat tombol `'Reset Pencarian'`.
  3. Menghapus catatan uji via ikon hapus dan dialog konfirmasi `'Hapus Catatan?'`.
  4. Berpindah tab ke `Pengumuman`, memfilter chip `Akademik`, pindah ke `Asisten AI` untuk menguji balasan mode fallback offline, dan membuka tab `QA & Audit`.
- **Catatan Lingkungan Eksekusi**: Host Windows tidak memiliki emulator Android aktif maupun toolchain Visual Studio C++ (MSVC) untuk build `-d windows`, sehingga `flutter test integration_test/app_test.dart` dijalankan pada target headless Flutter Tester menggunakan perintah:
  ```bash
  flutter test integration_test/app_test.dart -d flutter-tester -r expanded
  ```
  Seluruh langkah E2E selesai dan lulus dalam 26 detik (`00:26 +1: All tests passed!`).

![Praktikum 3a - Integration Test E2E, Analyze, Format & Sterilitas Layer](screenshots/04_integration_and_sterility.png)

### 2. Laporan Cakupan Baris (`flutter test --coverage`)

Pengukuran cakupan baris dieksekusi dengan `flutter test --coverage` ke berkas `coverage/lcov.info` terhadap 42 berkas sumber `lib/`:

| Lapisan / Modul | Baris Tereksekusi (`LH / LF`) | Persentase | Catatan Cakupan & Temuan |
| :--- | :---: | :---: | :--- |
| **Domain Layer** | `124 / 140` | **88.6%** | `add_note.dart`, `delete_note.dart`, `get_notes.dart`, `search_notes.dart`, `get_announcements.dart`, `announcement.dart`, `ai_prompt_guard.dart`, `send_ai_prompt.dart` masing-masing **100%** |
| **Presentation Layer** | `879 / 1021` | **86.1%** | `notes_page.dart` (**91.3%**), `add_note_dialog.dart` (**97.4%**), `empty_search_state.dart` (**100%**), `note_card.dart` (**100%**), `chat_message_bubble.dart` (**100%**), `audit_widgets.dart` (**100%**) |
| **Core Utilities** | `60 / 74` | **81.1%** | `format.dart` (**100%**), `app_theme.dart` (**100%**); cabang belum tersentuh di `perf_metrics.dart` (`41.2%`) |
| **Data Layer** | `201 / 274` | **73.4%** | `ai_local_cache_source.dart` (**100%**), `announcements_local_cache.dart` (**96.3%**), `announcements_remote_source.dart` (**94.7%**), `gemini_remote_source.dart` (**87.5%**), `note_repository_impl.dart` (**85.7%**) |
| **Total Proyek (`lib/`)** | **`1264 / 1509`** | **83.8%** | Seluruh bagian penting domain/state/UI teruji tanpa inflating test palsu pada kode platform native |

- **Temuan Terbuka & Evaluasi Kritis Coverage**:
  - `secure_api_key_vault.dart` (`1/12` = **8.3%**) dan `database_helper.dart` (`7/24` = **29.2%**) rendah di `flutter test` murni karena cabang native Keystore/Keychain serta inisialisasi file DB platform memerlukan runtime perangkat Android/iOS nyata (`MissingPluginException` ditangani aman di `readApiKey()`, sedangkan `saveApiKey`/`clearApiKey` diuji pada level aplikasi lewat `FakeVault`).
  - Sesuai prinsip QA, tingginya angka **83.8%** bukan jaminan mutlak bebas bug jika assertion tidak memeriksa nilai balik, kondisi batas, atau kegagalan error; seluruh skenario pada suite ini selalu memeriksa perubahan state dan penolakan input tidak valid, bukan sekadar memanggil method untuk menaikkan persentase.

![Praktikum 3b - Detail Rincian Cakupan Baris coverage/lcov.info](screenshots/05_coverage_lcov_report.png)

---

## Testing & Quality Assurance

Seluruh rangkaian pengujian otomatis (`test/` dan `integration_test/`), pemeriksaan format, static analyzer, serta audit sterilitas Clean Architecture diverifikasi pasca edit terakhir:

- [test/unit/note_validation_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/note_validation_test.dart) (`12 tests`): Validasi `AddNote`, `DeleteNote`, `SearchNotes`, `SendAiPrompt`, `AiPromptGuard`, kesetaraan entitas `Note`/`Announcement`, dan `GetNotes`.
- [test/unit/fake_vs_sqlite_repository_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/fake_vs_sqlite_repository_test.dart) (`6 tests`): `NoteRepositoryImpl` pada SQLite in-memory, `AiAssistantRepositoryImpl` cache vs fallback, `GeminiRemoteSource` error mapping, dan `AnnouncementRepositoryImpl` SWR vs `NetworkFailure`.
- [test/unit/format_and_clock_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/format_and_clock_test.dart) (`5 tests`): Determinisme `formatDateTime`, `formatTimeAgo` (`FixedClock`), `normalizeRoute`, dan `parseIdFromPath`.
- [test/unit/providers_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/providers_test.dart) (`3 tests`): Headless `ProviderContainer` untuk `NotesNotifier.loadMore`, `AnnouncementsNotifier`, `AiChatNotifier`, dan `ThemeModeNotifier`.
- [test/unit/regression_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/unit/regression_test.dart) (`3 tests`): Pengunci regresi `BUG-01..BUG-03`.
- [test/widget/notes_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/widget/notes_widget_test.dart) (`4 tests`): State `loading`/`empty`/`error`/`retry`, validasi dialog, pencarian kosong + reset, hapus catatan, dan 5x disposal dialog.
- [test/widget/announcements_and_ai_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/test/widget/announcements_and_ai_widget_test.dart) (`3 tests`): Filter kategori & retry pengumuman, `ApiKeyDialog` + chat PII redaction + clear chat, dan `AuditPage`.
- [integration_test/app_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_12_week_12_testing_quality_assurance/integration_test/app_test.dart) (`1 test`): Skenario E2E utama lintas 4 tab aplikasi.

### Hasil Eksekusi Pengujian Otomatis

Seluruh **36 unit & widget test** (`test/`) serta **1 E2E integration test** (`integration_test/`) lulus 100%, `dart format --output=none --set-exit-if-changed .` bersih, `flutter analyze` `No issues found!`, dan audit sterilitas menghasilkan `presHits=0`, `domHits=0`, `domFlutterHits=0`:

![Bukti 36 Unit & Widget Test Lulus Semua](screenshots/test_passed.png)

---

## Jawaban Pertanyaan Refleksi

### 1. Bug apa yang paling mungkin terlewat tanpa pengujian yang Anda tulis?

> **Jawaban:**
> Pertama, bug tata letak horizontal **43 piksel overflow** pada header `ChatMessageBubble` ketika judul `'Asisten Kampus'` bertemu badge `'Mode Offline Fallback'` pada lebar kartu sempit atau font berskala besar baru tertangkap secara nyata oleh `testWidgets` saat dirender di layar kecil/font `Ahem`, dan langsung diperbaiki menggunakan `Wrap`. Kedua, bug tersembunyinya error jaringan (`NetworkFailure`/`ServerFailure`) menjadi daftar kosong `[]` serta lolosnya angka PII (NIK/telepon) ke body HTTP AI saat validasi hanya diuji manual di UI happy-path sangat mudah terlewat tanpa `Fake` failure test dan regression test otomatis.

---

### 2. Bagian mana yang perlu fake, dan bagaimana fake itu membuat pengujian lebih konsisten?

> **Jawaban:**
> Bagian yang wajib memiliki kontrak antarmuka dan diganti **Fake / In-Memory** saat pengujian adalah `NoteRepository`/`Database` (pakai Fake list atau SQLite `inMemoryDatabasePath`), `AnnouncementsRemoteSource` dan `AiRemoteGateway` (pakai Fake/HTTP `MockClient` tanpa internet), `ApiKeyVault` (pakai `_FakeVault` di memori agar bebas ketergantungan Keystore OS), dan `AppClock` (pakai `FixedClock` agar assertion `formatTimeAgo` dan cache timestamp tidak bergantung jam sistem). Dengan fake, suite 36 test selalu deterministik, dapat mensimulasikan HTTP 429/503 dan koneksi putus seketika, serta selesai hanya dalam ~7 detik secara offline.

---

### 3. Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur Anda?

> **Jawaban:**
> **Widget test** (`test/widget/`) memverifikasi komponen layar secara terisolasi dan cepat (misalnya state loading via `Completer`, simulasi error + tombol `Coba Lagi`, validasi form dialog kosong, SnackBar yang menutupi tombol bawah, dan batas lebar flex widget) menggunakan Fake Repository sehingga penyebab kegagalan langsung menunjuk tepat ke satu widget/provider. Sebaliknya, **Integration test** (`integration_test/app_test.dart`) menjalankan `app.main()` secara utuh dengan SQLite FFI nyata, navigasi `GoRouter` `StatefulShellRoute`, dan interaksi penuh lintas 4 tab untuk memastikan seluruh lapisan domain, data, provider, hingga UI benar-benar tersambung mulus tanpa ketimpangan kontrak saat dipakai pengguna.

---

## Referensi Pendukung

- [Slide Minggu 12: Pengujian dan Jaminan Kualitas](https://jti-polinema.github.io/flutter-codelab/12-minggu-12-testing-quality-assurance/)
- [Testing Flutter apps](https://docs.flutter.dev/testing/overview)
- [Introduction to widget testing](https://docs.flutter.dev/cookbook/testing/widget/introduction)
- [Integration testing in Flutter](https://docs.flutter.dev/testing/integration-tests)
- [Dart test package](https://pub.dev/packages/test)
