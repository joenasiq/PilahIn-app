# PilahIn

PilahIn adalah aplikasi klasifikasi sampah berbasis Flutter yang membantu pengguna memilah 12 jenis sampah (organik dan anorganik) secara on-device menggunakan model YOLOv8n TFLite, dilengkapi penyimpanan cloud Firebase dan fitur gamifikasi.

## Fitur yang Tersedia
- **Autentikasi & Mode Tamu**: Masuk, daftar akun baru (`Firebase Auth`), dan masuk sebagai Tamu (data tamu disimpan lokal dan otomatis di-merge ke akun saat login/daftar).
- **Beranda & Navigasi**: Kartu level & progres poin yang tersinkronisasi, kartu streak, showcase lencana terbuka, misi harian unggulan, serta bottom navigation (Beranda, Pindai, Profil).
- **Pemindaian Multi-Objek (YOLOv8n TFLite)**: Mendukung kamera (preview 3:4, flash auto-off) dan galeri, mendeteksi hingga 5 objek sampah sekaligus dari 12 kelas dataset secara on-device.
- **Hasil & Panduan**: Menampilkan bounding box, kategori & jenis sampah, persentase keyakinan, kartu dampak lingkungan (*eco-impact*), popup perayaan streak, serta panduan pengelolaan sampah.
- **Riwayat**: Tersimpan per akun di Cloud Firestore (tamu di `SharedPreferences`), dilengkapi filter kategori/jenis, pencarian, detail, serta hapus dengan *undo*. File gambar hasil scan & crop tetap disimpan lokal di perangkat.
- **Profil & Foto Profil**: Statistik donut pemilahan, rincian sub-kategori, rincian poin harian, serta unggah/crop/lihat foto profil (terbuka mulai Level 2, disimpan terkompresi base64 di Firestore).
- **Misi, Lencana & Hadiah Login**: Misi harian/mingguan dengan klaim poin, 16 lencana koleksi (termasuk `Streak Login 7 Hari`), dan hadiah login harian otomatis.

## Teknologi Utama
- **Framework**: Flutter (`>=3.47.0`) / Dart (`>=3.13.0 <4.0.0`), target utama **Android**.
- **State Management & Routing**: `flutter_riverpod`, `go_router`.
- **Backend & Penyimpanan Hibrida**: `firebase_core`, `firebase_auth`, `cloud_firestore`, `shared_preferences`, `path_provider`.
- **Machine Learning (On-Device)**: `tflite_flutter` + `image` (`assets/models/pilahin_yolov8n.tflite` & `labels.txt`).
- **Kamera & Media**: `camera`, `image_picker`, `video_player`, `google_fonts`, `intl`.

## Cara Menjalankan
**Prasyarat**: Android Studio / Android SDK terpasang, perangkat fisik atau emulator Android, dan Flutter SDK berada pada path tanpa spasi (mis. `C:\flutter`).
1. Klon repositori dan pasang dependensi:
   ```powershell
   flutter pub get
   ```
2. Pastikan `android/app/google-services.json` tersedia dan akun demo sudah dibuat di Firebase Console (Authentication → Email/Password).
3. Jalankan aplikasi di perangkat/emulator Android:
   ```powershell
   flutter run
   ```
4. Analisis statis & pengujian otomatis:
   ```powershell
   flutter analyze
   flutter test
   ```
5. Build APK / App Bundle:
   ```powershell
   flutter build apk --release
   ```

**Akun Demo:**
- Email: `kel5pbl@gmail.com`
- Password: `pilahln123`

## Struktur Folder (Feature-First)
- `lib/core/`: Konstanta (`app_constants.dart`, `ml_config.dart`), tema, rute (`app_router.dart`), enum 12 jenis sampah (`waste_types.dart`), provider Firebase & tamu, serta widget bersama (`main_wrapper.dart`).
- `lib/features/auth/`: Login, registrasi, sesi Firebase Auth, dan auto-merge progres tamu.
- `lib/features/home/`: Beranda, kartu level, streak, showcase lencana, dan misi harian.
- `lib/features/scan/`: Kamera, galeri, crop 3:4, dan klasifikasi on-device `YoloWasteClassifier`.
- `lib/features/result/`: Layar hasil multi-objek, eco-impact, dan panduan pengelolaan.
- `lib/features/history/`: Repository riwayat hibrida (Firestore untuk akun, lokal untuk tamu) dan statistik pemilahan.
- `lib/features/profile/`: Profil pengguna, statistik donut, serta layanan crop/kompres/simpan foto profil.
- `lib/features/gamification/`: Misi harian/mingguan, 16 lencana, hadiah login harian, dan pipeline `ProgressionService`.
- `firebase/`: Security rules Firestore (`firestore.rules`) dan cadangan rules Storage (`storage.rules`).
- `docs/`: Rencana arsitektur data (`database_plan.md`), panduan aset media (`media_guide.md`), skenario uji (`test_cases.md`), dan referensi desain UI (`ui-design/`).

## Konfigurasi Penting
- **Konstanta**: `lib/core/constants/app_constants.dart` (`gamificationEnabled`, `avatarUnlockLevel`, `seedDemoHistory`, dll.) dan `lib/core/constants/ml_config.dart` (`lowConfidenceThreshold = 0.6`).
- **Security Rules Firestore**: Deploy `firebase/firestore.rules` ke Firebase Console sebelum test mode berakhir (`2026-12-03`).
- **Klasifikasi ML**: `wasteClassifierProvider` di `lib/features/scan/presentation/classification_controller.dart` memakai `YoloWasteClassifier` secara default; `MockWasteClassifier` tetap tersedia untuk override pada unit/widget test.
