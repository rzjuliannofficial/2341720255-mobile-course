# Threat Model Aplikasi Catatan & Asisten AI Kampus (`1.3.0+15`)

## 1. Prinsip Dasar
Aplikasi klien berjalan pada perangkat di bawah kendali pengguna (dapat hilang, di-root, atau disadap pada Wi-Fi publik). Oleh karena itu: **jangan pernah mempercayai klien** untuk keputusan otorisasi, dan lindungi data saat tersimpan maupun saat transit.

## 2. Inventaris Aset, Ancaman & Risiko Awal

| ID Aset | Aset yang Dilindungi | Klasifikasi (UU PDP) | Pelaku Ancaman | Jalur Serangan | OWASP 2024 | Kontrol yang Diterapkan | Risiko Awal |
| :--- | :--- | :--- | :--- | :--- | :---: | :--- | :---: |
| **AST-01** | Access Token & Refresh Token Sesi | Terbatas | Penyerang akses fisik / malware perangkat root | Ekstraksi `SharedPreferences`, backup ADB, kebocoran log | M1, M9 | `SecureTokenStore` (`FlutterSecureStorage`), `allowBackup="false"`, `SessionGuard` (revoke pada 401/403/logout) | **Tinggi** |
| **AST-02** | Gemini API Key Pengguna | Terbatas | Ekstraksi APK / kebocoran repositori Git | Hardcoding di Dart, `--dart-define`, atau commit `.env` | M1, M7 | Disimpan lokal di `SecureApiKeyVault` (`FlutterSecureStorage`), nol kunci di repo/kode | **Tinggi** |
| **AST-03** | Komunikasi REST API (Pengumuman & AI) | Konfidensial | Penyerang jaringan publik (MITM) | Downgrade ke HTTP cleartext atau CA palsu | M5, M8 | `PinnedDioFactory` (tolak `http://`, `badCertificateCallback => false`, dukungan CA pinning), `network_security_config.xml` | **Tinggi** |
| **AST-04** | Data Pribadi di Prompt & Log (NIK, HP, Email) | Konfidensial | Kebocoran telemetri / pihak ketiga | Pencatatan ke log debug, crash report, atau prompt AI mentah | M6 | `AiPromptGuard`, `TelemetrySanitizer`, `SecureLogger` (blokir kelas `terbatas`, nonaktif di release) | **Sedang** |
| **AST-05** | Catatan Akademik & Integritas Akses Objek | Konfidensial | Pengguna lain / input berbahaya | IDOR lintas akun, control character injection, payload raksasa | M3, M4 | `InputSecurityGuard` (validasi batas & karakter kontrol, mirror cek kepemilikan; otorisasi utama tetap di server) | **Sedang** |
| **AST-06** | Biner Rilis & Rantai Pasok Dependensi | Internal | Reverse engineer / paket usang | Dekompilasi simbol Dart & dependensi rentan | M2, M7 | Build `--obfuscate --split-debug-info=build/symbols`, `pubspec.lock` terkunci, audit `flutter pub outdated` | **Sedang** |
