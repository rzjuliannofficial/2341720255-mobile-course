# Laporan Praktikum Minggu 10: Integrasi Fitur AI

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 10 - AI Feature Integration & Smart Services  |

---

## Praktikum 1: Arsitektur AI, Secure API Key & Prompt Design

### 1. Deskripsi Praktikum

- Mengintegrasikan fitur **Asisten AI Kampus** ke dalam struktur feature-first Clean Architecture pada [lib/features/ai_assistant/](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/):
  ```text
  presentation (AiAssistantPage, AiChatNotifier, ApiKeyDialog)
        |
        v  bergantung ke
  domain (ChatMessage, AiPromptGuard, SendAiPrompt, ApiKeyVault, AiAssistantRepository)
        ^
        |  diimplementasikan oleh
  data (SecureApiKeyVault, GeminiRemoteSource, AiLocalCacheSource, AiAssistantRepositoryImpl)
  ```
- **Keamanan API Key**: Kunci Gemini API tidak pernah disimpan di kode sumber atau `SharedPreferences`, melainkan dikelola melalui [secure_api_key_vault.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/datasources/secure_api_key_vault.dart) berbasis `flutter_secure_storage` (Android Keystore / iOS Keychain) serta dialog input tersembunyi [api_key_dialog.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/presentation/widgets/api_key_dialog.dart).
- **Prompt Design Terkontrol**: System prompt pada [ai_prompt_guard.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/domain/entities/ai_prompt_guard.dart) menginstruksikan asisten menjawab ringkas dalam Bahasa Indonesia (maksimal 3 kalimat) hanya dari konteks catatan/pengumuman anonim tanpa mengulang data sensitif.

### 2. Bukti Screenshot

![Praktikum 1 - Tampilan Awal Asisten AI Kampus dan Quick Prompts](screenshots/01_ai_chat_empty_prompts.png)

![Praktikum 1 - Konfigurasi Gemini API Key Terenkripsi](screenshots/02_ai_api_key_dialog.png)

---

## Praktikum 2: Chat Interface, Streaming Response, PII Guard & Local Cache

### 1. Deskripsi Praktikum

- Mengimplementasikan [gemini_remote_source.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/datasources/gemini_remote_source.dart) menggunakan `package:http` (`http.Client` terinjeksi dan otomatis ditutup saat container dibuang) ke endpoint `generateContent` dengan batas waktu 12 detik serta pemetaan error HTTP 401/403, 429, dan timeout.
- Menerapkan penyamaran data pribadi otomatis (**PII Redaction**) pada domain layer ([ai_prompt_guard.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/domain/entities/ai_prompt_guard.dart)) sebelum prompt keluar dari perangkat: NIK 16 digit -> `[NIK_DISAMARKAN]`, nomor telepon -> `[TELEPON_DISAMARKAN]`, email -> `[EMAIL_DISAMARKAN]`, dan pola API key -> `[KEY_DISAMARKAN]`.
- Mengimplementasikan cache lokal SQLite pada tabel `ai_cache` ([ai_local_cache_source.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/datasources/ai_local_cache_source.dart)) sehingga pertanyaan identik kedua langsung dijawab dengan badge **Cache Lokal** tanpa membebani kuota request harian.
- Menyajikan progres jawaban secara bertahap (streaming kata demi kata) dan indikator loading pada [ai_assistant_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/presentation/pages/ai_assistant_page.dart).

### 2. Bukti Screenshot

![Praktikum 2 - Redaksi PII Otomatis, Gemini API, dan Hit Cache Lokal](screenshots/03_ai_chat_pii_redacted_reply.png)

---

## Praktikum 3: Privasi, Kontrol Biaya, Error Handling & Fallback Offline

### 1. Skenario 1: Kontrol Kuota Harian & Fallback Offline

- Use case [send_ai_prompt.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/domain/usecases/send_ai_prompt.dart) membatasi panjang prompt maksimal 500 karakter dan kuota harian maksimal 20 permintaan (`dailyRequestLimit = 20`) untuk mencegah lonjakan biaya API.
- Pada [ai_assistant_repository_impl.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart), apabila API key belum diisi atau koneksi gagal sementara opsi **Fallback Offline** aktif, sistem secara transparan menyajikan respons berlabel **Fallback Offline** yang merangkum catatan dan pengumuman lokal. Jika opsi fallback dimatikan, UI menampilkan `MaterialBanner` error yang informatif.
- **Bukti Screenshot**:

  ![Praktikum 3 - Mode Fallback Offline Saat API Key Kosong atau Gangguan Jaringan](screenshots/04_ai_offline_fallback.png)

---

### 2. Skenario 2: Audit Keamanan & Sterilitas Layer

- Memverifikasi melalui tab **Audit AI** ([audit_page.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/audit/presentation/pages/audit_page.dart)) dan pengecekan grep bahwa lapisan presentation tidak menyentuh `FlutterSecureStorage`, `http`, maupun SQLite secara langsung, sedangkan `domain/` tetap pure Dart.
- **Bukti Screenshot**:

  ![Praktikum 3 - Halaman Audit Keamanan AI di Aplikasi](screenshots/05_ai_security_audit.png)

---

### 3. Skenario 3: Verifikasi Static Analysis, Formatter & Sterilitas

- Menjalankan verifikasi penuh:
  - Grep sterilitas Presentation: **0 pelanggaran**
  - Grep sterilitas Domain & Core: **0 import Flutter/HTTP/SQLite/SecureStorage**
  - `dart format --output=none --set-exit-if-changed .`: **0 changed**
  - `flutter analyze`: **No issues found!**
- **Bukti Screenshot**:

  ![Praktikum 3 - Verifikasi Sterilitas, Formatter & Static Analysis](screenshots/06_sterility_analyze_format.png)

---

## Tabel Risiko & Mitigasi Integrasi AI

| Risiko | Dampak pada Aplikasi Mobile | Mitigasi yang Diimplementasikan | Bukti Lokasi Kode |
| :--- | :--- | :--- | :--- |
| **Kebocoran data pribadi pengguna (PII)** | NIK, nomor HP, atau email terkirim ke server AI pihak ketiga. | `AiPromptGuard.sanitizePrompt()` mendeteksi dan menyamarkan NIK, telepon, email, serta pola API key sebelum request dikirim. | [ai_prompt_guard.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/domain/entities/ai_prompt_guard.dart) |
| **Kebocoran API key dari APK/repo** | Kunci disalahgunakan pihak luar dan menguras kuota akun. | Disimpan terenkripsi di Android Keystore / iOS Keychain via `SecureApiKeyVault`, bukan di kode atau `SharedPreferences`. | [secure_api_key_vault.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/datasources/secure_api_key_vault.dart) |
| **Biaya API melonjak / spam request** | Tagihan membengkak atau terkena HTTP 429 berulang. | Cache SQLite `ai_cache`, pembatasan 500 karakter per prompt, dan kuota harian `20` request pada `SendAiPrompt`. | [send_ai_prompt.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/domain/usecases/send_ai_prompt.dart) |
| **API error / down / mode offline** | Layar macet atau menampilkan stack trace mentah. | Timeout 12 detik, pemetaan `ServerFailure`/`NetworkFailure`, dan mode **Fallback Offline** berlabel jujur. | [ai_assistant_repository_impl.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/lib/features/ai_assistant/data/repositories/ai_assistant_repository_impl.dart) |

---

## Log Prompt & AI Verification Checklist (Konsolidasi)

Bagian ini mengonsolidasikan dokumentasi system prompt, user prompt uji, serta hasil verifikasi keamanan fitur AI di `README.md` (tanpa folder `docs/` terpisah).

### 1. System Prompt & Contoh User Prompt

```text
System Prompt:
Kamu asisten akademik kampus Polinema yang ramah. Jawab singkat dalam Bahasa Indonesia
(maksimal 3 kalimat), gunakan hanya konteks catatan/pengumuman terlampir, dan jangan
pernah meminta atau mengulang data pribadi sensitif.

User Prompt (Uji Redaksi PII):
"Ringkas jadwal untuk NIK 3507123456789012"
-> Terkirim ke API setelah sanitasi:
"Ringkas jadwal untuk NIK [NIK_DISAMARKAN]"
```

### 2. Tabel Verifikasi Implementasi Fitur AI

| No | Poin Verifikasi Teknis | Status | Catatan Verifikasi |
| :--- | :--- | :---: | :--- |
| 1 | **API key bebas hardcode & tersimpan terenkripsi?** | ✅ Lolos | Memakai `FlutterSecureStorage` melalui kontrak `ApiKeyVault`. |
| 2 | **PII disamarkan sebelum request HTTP keluar?** | ✅ Lolos | Diuji di `ai_assistant_test.dart` dan terlihat badge `Privasi: NIK disamarkan otomatis` pada UI. |
| 3 | **Cache lokal mencegah request berulang?** | ✅ Lolos | Terverifikasi pada `ai_assistant_test.dart` (`callCount == 1` untuk dua panggilan identik) dan badge `Cache Lokal`. |
| 4 | **Fallback offline bekerja tanpa crash?** | ✅ Lolos | Saat API key kosong atau network error, `AiAssistantRepositoryImpl` merangkum konteks lokal secara jujur. |
| 5 | **`ScrollController` & `TextEditingController` di-dispose?** | ✅ Lolos | Kedua controller dibuang di `dispose()` pada `AiAssistantPage` dan `ApiKeyDialog`. |

### 3. Cara Menjalankan Proyek

```bash
cd _10_week_10_ai_feature_integration
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter run -d chrome
```

---

## Testing & Quality Assurance

Pengujian otomatis meliputi unit test PII guard, rate limit, HTTP client mock, cache SQLite, dan interaksi widget:

- [test/ai_assistant_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/test/ai_assistant_test.dart): Menguji `AiPromptGuard.sanitizePrompt`, `SendAiPrompt` (empty input & kuota 20/hari), `GeminiRemoteSource` (`MockClient` HTTP 200/401/429), cache hit & offline fallback di `AiAssistantRepositoryImpl`, serta persistensi `AiLocalCacheSource` di SQLite in-memory.
- [test/widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_10_week_10_ai_feature_integration/test/widget_test.dart): Menguji `AiAssistantPage` (pengiriman prompt, badge redaksi NIK, reply Gemini API), `ApiKeyDialog` (simpan kunci terenkripsi), `NotesPage`, `AnnouncementsPage`, `AuditPage`, dan `ThemeModeNotifier`.

### Hasil Eksekusi Pengujian Otomatis

Seluruh 32 pengujian unit, repository, dan widget lulus 100% (`flutter test -r expanded`):

![Bukti Pengujian Otomatis Lulus](screenshots/test_passed.png)

---

## Jawaban Pertanyaan Refleksi

### 1. Fitur AI mana yang Anda integrasikan dan mengapa?

> **Jawaban:**
> Fitur yang diintegrasikan adalah **Asisten AI Kampus berbasis Chat** yang terhubung ke konteks catatan kuliah serta pengumuman akademik lokal. Fitur ini dipilih karena paling relevan membantu mahasiswa meringkas catatan belajar dan mengecek agenda kampus langsung dari aplikasi yang sudah memiliki data catatan SQLite dan pengumuman.

---

### 2. Bagaimana Anda melindungi privasi pengguna saat menggunakan AI API?

> **Jawaban:**
> Perlindungan privasi diterapkan pada tiga lapis: (1) menyimpan API key di hardware-backed storage (`FlutterSecureStorage`) melalui `SecureApiKeyVault`, (2) menyamarkan pola sensitif seperti NIK 16 digit, nomor telepon, email, dan API key melalui `AiPromptGuard.sanitizePrompt` sebelum request HTTP keluar, serta (3) hanya mengirimkan ringkasan judul catatan dan judul pengumuman tanpa data identitas akun pengguna.

---

### 3. Fallback apa yang Anda sediakan jika layanan AI error?

> **Jawaban:**
> Sistem menyediakan fallback berjenjang: pertama memeriksa tabel cache SQLite `ai_cache` untuk pertanyaan identik yang sudah pernah dijawab; kedua, jika jaringan terputus, API mengembalikan status 401/429/5xx, atau API key belum diisi, `AiAssistantRepositoryImpl` menghasilkan respons berlabel **Fallback Offline** berbasis data lokal atau menampilkan `MaterialBanner` error ramah saat mode strict diaktifkan.

---

### 4. Satu hal yang Anda pelajari tentang UX fitur AI di mobile?

> **Jawaban:**
> Latensi respons LLM di mobile terasa jauh lebih responsif bila dikombinasikan dengan cache lokal instan, penyajian progres teks bertahap, quick-prompt chips agar pengguna tidak bingung mengetik dari nol, serta label sumber jawaban yang jujur (**Gemini API**, **Cache Lokal**, atau **Fallback Offline**) agar pengguna selalu mengetahui apakah informasi berasal dari cloud atau mode offline.

---

## Referensi Pendukung

- [Slide Kuliah: Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/)
- [Google Gemini API: generateContent](https://ai.google.dev/api/generate-content)
- [Dokumentasi Package `flutter_secure_storage`](https://pub.dev/packages/flutter_secure_storage)
- [Dokumentasi Package `http`](https://pub.dev/packages/http)
- [Riverpod Documentation](https://riverpod.dev/)
