# Laporan Praktikum Minggu 15: Secure Mobile Development

| Data Mahasiswa     | Keterangan                                           |
| :----------------- | :--------------------------------------------------- |
| **Mata Kuliah**    | Pemrograman Mobile                                   |
| **Dosen Pengampu** | Agung Nugroho Pramudhita, S.T., M.T.                 |
| **Nama Mahasiswa** | Nabhan Rizqi Julian Saputro                          |
| **NIM**            | `2341720255`                                         |
| **Kelas**          | TI - 3F                                              |
| **Minggu / Modul** | Minggu 15 - Secure Mobile Development (OWASP Top 10) |

---

## Ruang Lingkup & Dokumen Review Keamanan

Minggu 15 memposisikan keamanan sebagai properti sistem pada aplikasi **Catatan & Asisten AI Kampus (`1.3.0+15`)** melalui threat modeling, hardening kode dan konfigurasi Android, pengujian negatif, serta pencatatan risiko sisa:

- [docs/threat-model.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/docs/threat-model.md): Inventaris 6 aset aplikasi (`AST-01` s.d. `AST-06`), klasifikasi UU PDP, jalur serangan, kontrol, dan risiko awal.
- [docs/security-review.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/docs/security-review.md): 5 temuan nyata (`SEC-001` s.d. `SEC-005`) lengkap dengan bukti sebelum/sesudah dan status verifikasi.
- [docs/risk-register.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/docs/risk-register.md): Risiko sisa (`RSK-01` s.d. `RSK-04`), justifikasi penerimaan risiko sementara, dan rencana tindak lanjut.

---

## Praktikum 1: Pemetaan OWASP Mobile Top 10 (2024) & Hardening Nyata

Empat kelompok perbaikan keamanan nyata diterapkan pada kode dan konfigurasi (melampaui batas minimal 3 perbaikan):

| Kategori OWASP | Perbaikan Nyata yang Diterapkan | Lokasi Implementasi |
| :---: | :--- | :--- |
| **M1, M3, M9** | Abstraksi `TokenStore` + `SecureTokenStore` (`FlutterSecureStorage`), deteksi kedaluwarsa UTC, masking tampilan (`jwt_***99`), serta pencabutan otomatis via `SessionGuard.handleAuthStatus(401/403)` | [token_store.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/lib/core/security/token_store.dart) |
| **M5, M8** | `PinnedDioFactory` menolak cleartext `http://` & kredensial URL, menetapkan `badCertificateCallback = (_, _, _) => false`, mendukung `SecurityContext(withTrustedRoots: false)` untuk CA pinning, serta hardening `AndroidManifest.xml` (`allowBackup="false"`, `usesCleartextTraffic="false"`, `network_security_config.xml`) | [pinned_dio_factory.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/lib/core/network/pinned_dio_factory.dart) |
| **M6 & UU PDP** | `SecureLogger` dengan 4 klasifikasi data (`publik`, `internal`, `konfidensial`, `terbatas`), penekanan total pada build release (`!kDebugMode`), pemblokiran log kelas `terbatas`, dan penyamaran PII/token | [secure_logger.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/lib/core/security/secure_logger.dart) |
| **M3, M4, M7** | `InputSecurityGuard` (menolak null byte, control char, input melebihi batas, dan akses lintas pemilik/IDOR) serta dukungan build obfuscation (`flutter build appbundle --release --obfuscate --split-debug-info=build/symbols`) | [input_security_guard.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/lib/core/security/input_security_guard.dart) |

### Bukti Screenshot (Dashboard Security Hardening & Uji Kontrol Interaktif)

![Praktikum 1 - Dashboard Security Hardening, Masking Token & Penolakan Cleartext HTTP](screenshots/01_security_hardening_dashboard.png)

---

## Praktikum 2: Pengujian Keamanan, Uji Negatif & Regresi

Pengujian keamanan ditempatkan di [security_hardening_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/test/unit/security_hardening_test.dart) dan [announcements_and_ai_widget_test.dart](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/test/widget/announcements_and_ai_widget_test.dart) menggunakan `FakeTokenStore` / `_MemoryTokenStore`:

- **Siklus Token & Revoke**: simpan token, masking (`jwt_***99`), deteksi kedaluwarsa lewat `FixedClock`, hapus total saat logout maupun HTTP `401`/`403`.
- **Komunikasi Aman**: validasi URL HTTPS lolos, sedangkan `http://` cleartext dan kredensial dalam URL (`https://admin:pass@host`) dilempar `ArgumentError`.
- **Logging & Privasi**: `SecureLogger(isDebugMode: false)` menekan seluruh output; kelas `DataClassification.terbatas` diblokir; email dan Bearer token tersamarkan.
- **Uji Negatif (M3 & M4)**: input kosong, null byte (`\x00`), payload melebihi batas, dan akses objek lintas user (IDOR) seluruhnya ditolak.
- **Hasil Verifikasi**: `dart format` (`0 changed`), `flutter analyze --fatal-infos` (`No issues found!`), dan **51 / 51 tests passed** dengan cakupan LCOV `1441 / 1742` (**82.7%** pada 51 berkas `lib/`).
- **Catatan Keterbatasan Perangkat**: Host tidak memiliki emulator Android aktif sehingga demo `adb shell run-as` dan pemeriksaan Keystore fisik dicatat sebagai risiko terbuka (`RSK-03`) pada [docs/risk-register.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/docs/risk-register.md) tanpa membuat bukti palsu.

![Praktikum 2 - Verifikasi 51 Test Lulus, Uji Negatif Keamanan & LCOV 82.7%](screenshots/02_security_tests_and_lcov.png)

---

## AI Challenge: Review Keamanan dengan Verifikasi Manual

### 1. Prompt & Konteks Tersamar
- **Prompt**: *"Peran: reviewer keamanan aplikasi mobile. Konteks: aplikasi Flutter, autentikasi JWT, Dio, penyimpanan lokal. Tugas: petakan potongan kode klien Dio dan penyimpanan token berikut ke OWASP Mobile Top 10 (2024). Berikan kategori, alasan, dampak, bukti yang perlu diperiksa, dan langkah verifikasi. Tandai ketidakpastian."*
- **Sanitasi Sebelum Pengiriman**: hanya potongan kode `dio_client.dart` dan `token_store.dart` yang dikirim; seluruh API key, URL internal, dan kredensial dihapus sebelum dikirim ke AI.

### 2. AI Verification Checklist & Koreksi Manual

| Pemeriksaan Verifikasi | Hasil Evaluasi Manual |
| :--- | :--- |
| Apakah temuan merujuk kode yang benar-benar ada? | Ya, AI menyoroti absennya validasi HTTPS dan pencabutan token 401/403 pada versi sebelumnya. |
| Apakah ada *false positive*? | Ya: AI menyarankan menambah `AndroidOptions(encryptedSharedPreferences: true)`. Pada `flutter_secure_storage: ^11.2.0` di proyek ini, opsi tersebut sudah usang/digantikan enkripsi default Keystore AES-GCM, sehingga saran AI **ditolak** setelah verifikasi dokumentasi paket dan `flutter analyze --fatal-infos`. |
| Apakah ada *false negative* yang terlewat AI? | Ya: AI tidak menyebutkan konfigurasi `android:allowBackup="false"` dan `network_security_config.xml` di `AndroidManifest.xml` karena berkas manifest tidak disertakan di prompt awal; keduanya ditambahkan manual (`SEC-002`). |
| Apakah perbaikan teruji tanpa regresi? | Ya: dibuktikan dengan 7 unit/negative test baru di `security_hardening_test.dart` dan total 51/51 test hijau. |

### 3. Refactoring Challenge
- **Temuan Prioritas Tinggi yang Dipilih**: `SEC-003` (penolakan cleartext HTTP & dukungan TLS pinning) dan `SEC-001` (pencabutan token 401/403).
- **Keputusan Akhir**: Memisahkan `PinnedDioFactory` dan `TokenStore`/`SessionGuard` ke modul `lib/core/network/` dan `lib/core/security/` agar dapat diuji deterministik tanpa menyentuh server produksi, serta menunda pengikatan CA pin statis hingga domain backend kampus sendiri tersedia (`RSK-02`).

---

## Mini Project / Industry Challenge: Review Keamanan Aplikasi Kampus

Skenario: **Aplikasi Portal Akademik & Catatan Mahasiswa Kampus**.

1. **Tiga Aset Paling Kritis & Ancamannya**:
   - **Token Sesi SSO Mahasiswa (JWT + Refresh Token)**: ancaman pencurian sesi via backup ADB, perangkat root, atau kebocoran log (`M1`, `M9`).
   - **Data Pribadi & Akademik Mahasiswa (NIM, NIK, Transkrip)**: ancaman kebocoran privasi UU PDP lewat telemetri/AI prompt dan akses IDOR lintas NIM (`M3`, `M6`).
   - **Integritas Komunikasi API Portal Kampus**: ancaman penyadapan MITM di Wi-Fi kampus publik atau downgrade ke HTTP (`M5`).
2. **Dua Kontrol Wajib Diterapkan**:
   - Penyimpanan token eksklusif di `FlutterSecureStorage` + rotasi & revoke server pada logout/401 (`M1`, `M9`).
   - Penegakan HTTPS penuh (`usesCleartextTraffic="false"`, `badCertificateCallback => false`, otorisasi server per-NIM) (`M3`, `M5`).
3. **Dua Risiko yang Secara Sadar Diterima (dengan Justifikasi)**:
   - **Belum memasang certificate pinning pada tahap MVP**: menghindari pemadaman total aplikasi (*bricking*) sebelum tim infrastruktur kampus memiliki proses rotasi CA otomatis dan backup pin (`RSK-02`).
   - **SQLite lokal catatan non-sensitif tanpa SQLCipher di fase 1**: menjaga performa pencarian offline dan jadwal rilis sambil memisahkan seluruh data sensitif (token & kunci) ke Keystore/Keychain (`RSK-01`).
4. **Rencana Verifikasi 1 Sprint (2 Minggu)**:
   - Hari 1–3: Threat model + audit statis `flutter analyze --fatal-infos` + secret scan di CI.
   - Hari 4–7: Implementasi `TokenStore`, `PinnedDioFactory`, `SecureLogger`, dan hardening manifest Android.
   - Hari 8–10: Penulisan unit test, uji negatif (401/403, IDOR, cleartext, PII redaction), dan regresi CI.
   - Hari 11–14: Uji build `--obfuscate --split-debug-info`, pemeriksaan `adb shell run-as` pada perangkat uji, serta finalisasi `risk-register.md`.
5. **Trade-off Keamanan, Kegunaan & Jadwal**:
   - Memilih `FlutterSecureStorage` + `allowBackup="false"` sedikit mengurangi kemudahan pindah perangkat otomatis (user perlu login ulang), tetapi sangat menurunkan risiko pencurian sesi tanpa memperlambat jadwal rilis. Sebaliknya, menunda certificate pinning dan SQLCipher sampai infrastruktur rotasi siap mencegah gangguan ketersediaan (*availability*) yang jauh lebih merugikan mahasiswa.

---

## Refleksi

1. **Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?**
   Kebocoran kredensial sesi (`M1`/`M9`) dan kegagalan otorisasi server/IDOR (`M3`), karena keduanya langsung memberi akses tidak sah ke akun dan data pribadi mahasiswa lain.
2. **Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskan perbaikannya?**
   Sebelumnya belum ada `TokenStore` terisolasi dengan revoke `401/403`, belum ada `allowBackup="false"`/`usesCleartextTraffic="false"` pada manifest Android, serta belum ada `PinnedDioFactory` dan `SecureLogger`. Prioritas diberikan pada risiko ber-severity **Tinggi** (`SEC-001` s.d. `SEC-003`) terlebih dahulu sebelum `SEC-004` dan `SEC-005`.
3. **Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?**
   Saran AI untuk menambahkan `AndroidOptions(encryptedSharedPreferences: true)` ditolak karena tidak sesuai dengan `flutter_secure_storage: ^11.2.0` yang terpasang di proyek; hal ini dibuktikan melalui pemeriksaan paket dan analyzer.
4. **Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?**
   Penundaan SQLCipher untuk tabel catatan non-sensitif (`RSK-01`) dan penundaan CA pinning hingga backend kampus memiliki prosedur rotasi sertifikat (`RSK-02`), keduanya didokumentasikan dengan pemilik dan syarat peninjauan ulang di [docs/risk-register.md](file:///c:/laragon/www/Kuliah/2341720255-mobile-course/_15_week_15_secure_mobile_development/docs/risk-register.md).
