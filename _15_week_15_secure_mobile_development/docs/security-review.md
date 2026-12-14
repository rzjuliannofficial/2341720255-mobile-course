# Security Review & Hardening Evidence (`1.3.0+15`)

## 1. Ringkasan Temuan & Perbaikan Nyata

Seluruh temuan berikut diidentifikasi melalui audit statis kode sumber, konfigurasi `AndroidManifest.xml`, serta verifikasi perilaku penyimpanan, jaringan, dan logging.

| ID | Temuan | OWASP | Bukti (Sebelum) | Dampak | Kemungkinan | Severity | Mitigasi (Sesudah) | Status |
| :--- | :--- | :---: | :--- | :--- | :---: | :---: | :--- | :---: |
| **SEC-001** | Belum ada abstraksi siklus hidup token sesi (expiry & revoke 401/403) | M1, M3, M9 | Sesi belum dipisahkan ke kontrak `TokenStore` yang dapat diuji & dicabut otomatis | Token lama tetap tersimpan di perangkat setelah sesi berakhir atau dicabut | Sedang | **Tinggi** | Menambahkan `TokenStore`, `SecureTokenStore` (`FlutterSecureStorage`), `maskForDisplay`, dan `SessionGuard.handleAuthStatus(401/403)` di `lib/core/security/token_store.dart`. Diverifikasi lewat `security_hardening_test.dart`. | **Diperbaiki** |
| **SEC-002** | `AndroidManifest.xml` belum menonaktifkan `allowBackup` dan `usesCleartextTraffic` | M5, M8 | `android/app/src/main/AndroidManifest.xml` tidak memiliki `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, maupun `networkSecurityConfig` | Backup ADB/cloud dapat mengekspor data lokal; trafik HTTP cleartext tidak diblokir di tingkat OS | Sedang | **Tinggi** | Menambahkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, `android:networkSecurityConfig="@xml/network_security_config"`, serta `res/xml/network_security_config.xml` (`cleartextTrafficPermitted="false"`). | **Diperbaiki** |
| **SEC-003** | Klien HTTP belum memiliki factory penegak HTTPS & dukungan certificate pinning | M5 | URL cleartext `http://` atau kredensial dalam URL tidak ditolak secara eksplisit saat inisialisasi Dio | Rentan terhadap salah konfigurasi endpoint cleartext atau serangan MITM | Sedang | **Tinggi** | Menambahkan `PinnedDioFactory.validateHttpsBaseUrl()` dan `buildPinnedDio()` (`SecurityContext(withTrustedRoots: false)` + `badCertificateCallback = (_, _, _) => false`) di `lib/core/network/pinned_dio_factory.dart`. | **Diperbaiki** |
| **SEC-004** | Logging debug belum terikat klasifikasi data dan penekanan otomatis pada release | M6 | Tidak ada `SecureLogger` terpusat yang membedakan tingkat sensitivitas data (UU PDP) | Potensi kebocoran token/email/NIK pada log konsol perangkat | Sedang | **Sedang** | Menambahkan `SecureLogger` + `DataClassification` (`publik`, `internal`, `konfidensial`, `terbatas`) di `lib/core/security/secure_logger.dart` yang menonaktifkan log saat `!kDebugMode`, memblokir kelas `terbatas`, dan menyamarkan PII. | **Diperbaiki** |
| **SEC-005** | Belum ada uji negatif terpusat untuk control-character injection dan IDOR | M3, M4 | Validasi domain hanya memeriksa panjang/kosong pada catatan, belum ada guard karakter kontrol & kepemilikan objek | Input rusak (null byte) atau kebocoran tampilan objek lintas akun | Rendah | **Sedang** | Menambahkan `InputSecurityGuard` (`validateTextInput`, `assertOwnerAccess`) di `lib/core/security/input_security_guard.dart` beserta 2 suite uji negatif di `security_hardening_test.dart`. | **Diperbaiki** |

---

## 2. Bukti Audit Statis & Verifikasi Otomatis

- Pencarian pola rahasia (`api_key|secret|password|token`) pada `lib/`: seluruh kecocokan adalah nama kunci penyimpanan (`auth_access_token`, `ai_api_key`), pola regex redaksi, atau teks demo lokal yang disamarkan (`Bearer [REDACTED_TOKEN]`); **0 credential produksi tertanam**.
- `dart format --output=none --set-exit-if-changed .`: 70 berkas (`0 changed`).
- `flutter analyze --fatal-infos`: `No issues found!`.
- `flutter test --coverage`: **51 / 51 tests passed** (termasuk 7 unit & negative security test baru serta widget test interaktif dengan `_MemoryTokenStore`).
