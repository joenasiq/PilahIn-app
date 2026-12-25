# Dokumentasi & Laporan Pengujian PilahIn

Dokumen ini memuat strategi pengujian perangkat lunak, hasil eksekusi pengujian otomatis (*unit*, *widget*, dan *integration/E2E*), ringkasan *code coverage*, daftar kasus uji fungsional, serta catatan temuan regresi untuk kebutuhan Penjaminan Mutu Perangkat Lunak (PMPL).

---

## 1. Strategi & Kerangka Pengujian (Flutter)

Karena aplikasi **PilahIn** dibangun menggunakan **Flutter (Dart)** dan bukan Android Native (Java/Kotlin), framework pengujian standar Android dipetakan ke padanan resminya pada ekosistem Flutter:

| Jenis Pengujian | Rekomendasi Android Native | Padanan Resmi di Flutter (Digunakan) | Lokasi di Proyek |
|---|---|---|---|
| Unit Test & Widget/UI Test | JUnit | `flutter_test` (SDK Flutter) | `test/` (37 file) |
| Instrumented / End-to-End UI Test | Espresso | `integration_test` (SDK Flutter) | `integration_test/app_e2e_test.dart` (1 file) |
| Code Coverage | JaCoCo | `flutter test --coverage` (`lcov.info`) | `coverage/lcov.info` |
| Static Code Analysis | Android Lint | `dart analyze` / `flutter analyze` | Seluruh `lib/`, `test/`, `integration_test/` |

---

## 2. Ringkasan Hasil Pengujian Otomatis

**Tanggal Eksekusi:** 13 Desember 2026  
**Perintah:** `flutter test --coverage`

| Metrik | Hasil |
|---|---|
| Total File Uji (`test/`) | 37 file |
| Total Skenario Uji (`test/`) | 249 skenario |
| Lulus (*Passed*) | **224** (89,96%) |
| Gagal (*Failed*) | **25** (10,04% — berasal dari 3 akar masalah, lihat Bagian 6) |
| Total File E2E (`integration_test/`) | 1 file (3 skenario: `E2E-01` s.d. `E2E-03`) |
| Status E2E (`dart analyze`) | Bersih (`No issues found`), siap dijalankan di perangkat/emulator Android |
| **Total Code Coverage** | **65,34%** (4.730 / 7.239 baris kode tereksekusi) |

### Rincian Code Coverage per Modul

| Modul | Jumlah File | Baris Teruji / Total | Persentase |
|---|---:|---:|---:|
| `features/splash` | 1 | 10 / 10 | 100,0% |
| `features/home` | 12 | 387 / 498 | 77,7% |
| `features/profile` | 12 | 1.526 / 1.980 | 77,1% |
| `features/result` | 9 | 731 / 966 | 75,7% |
| `features/gamification` | 30 | 891 / 1.208 | 73,8% |
| `features/history` | 6 | 394 / 706 | 55,8% |
| `features/scan` | 9 | 388 / 776 | 50,0% |
| `features/auth` | 6 | 199 / 431 | 46,2% |
| `features/voucher` *(fitur baru)* | 4 | 9 / 405 | 2,2% |
| `core/*` & `lib/app.dart` | 13 | 195 / 259 | 75,3% |
| **Total Keseluruhan** | **102** | **4.730 / 7.239** | **65,34%** |

> **Catatan:** Modul `features/voucher` baru ditambahkan sehingga belum memiliki unit/widget test tersendiri (coverage 2,2%). Penambahan pengujian untuk fitur voucher akan meningkatkan coverage keseluruhan secara signifikan.

---

## 3. Daftar Kasus Uji Fungsional

| ID | Modul | Skenario | Langkah | Hasil yang Diharapkan | Status | Referensi / Catatan |
|---|---|---|---|---|---|---|
| TC-01 | Autentikasi | Login dengan kredensial benar | 1. Buka aplikasi<br>2. Masukkan `kel5pbl@gmail.com` dan `Pilahin123`<br>3. Tekan "Masuk" | Berhasil login dan masuk ke Beranda. | Siap E2E Android | Tercakup di `E2E-03` (`integration_test/app_e2e_test.dart`) & `app_flow_test.dart` (terdampak DEF-01) |
| TC-02 | Autentikasi | Login dengan kredensial salah | 1. Buka aplikasi<br>2. Masukkan email salah dan sandi sembarang<br>3. Tekan "Masuk" | Tampil notifikasi pesan error autentikasi. | Perlu Uji Perangkat | Membutuhkan respons langsung Firebase Auth di Android |
| TC-03 | Autentikasi | Validasi form login kosong & format salah | 1. Buka aplikasi<br>2. Kosongkan email/password atau isi format salah<br>3. Tekan "Masuk" | Form menampilkan teks peringatan validasi (`Email wajib diisi`, `Kata sandi wajib diisi`, `Format email tidak valid`). | **Lulus (Otomatis)** | `test/features/auth/presentation/login_screen_test.dart` & `E2E-01` |
| TC-04 | Autentikasi | Masuk sebagai tamu | 1. Buka aplikasi<br>2. Tekan "Masuk Sebagai Tamu" | Masuk ke Beranda dengan mode tamu (profil menampilkan status Tamu). | **Lulus (Otomatis)** | `test/integration/app_flow_test.dart` (Alur 1) & `E2E-02` |
| TC-05 | Autentikasi | Sesi tersimpan (Persistensi) | 1. Login berhasil<br>2. Tutup aplikasi paksa (*kill*)<br>3. Buka aplikasi kembali | Langsung diarahkan ke Beranda tanpa login ulang. | Perlu Uji Perangkat | Perlu uji *cold restart* di perangkat Android |
| TC-06 | Profil | Keluar akun (Logout) | 1. Buka tab Profil<br>2. Tekan "Keluar"<br>3. Konfirmasi dialog `Keluar dari akun?` | Sesi dihapus, pengguna diarahkan ke layar Login. | **Lulus (Otomatis)** | `test/integration/app_flow_test.dart` (Alur 1), `profile_screen_test.dart`, & `E2E-02` |
| TC-07 | Navigasi | Navigasi Bottom Tab | 1. Di Beranda, tekan tab Pindai, lalu tab Profil, lalu Beranda | Layar berpindah sesuai tab tanpa error, *state* terjaga. | **Gagal (Regresi)** | `test/features/home/presentation/home_screen_test.dart` (terdampak **DEF-01**) |
| TC-08 | Navigasi | Perilaku tombol Back sistem | 1. Di tab Pindai/Profil, tekan Back sistem (Android) | Kembali ke tab Beranda. Jika di Beranda, tekan 2x untuk keluar. | **Lulus (Otomatis)** | `test/integration/system_back_navigation_test.dart` |
| TC-09 | Pindai | Izin kamera diizinkan | 1. Buka tab Pindai (pertama kali)<br>2. Izinkan akses kamera | Kamera langsung terbuka dan menampilkan *preview*. | Perlu Uji Perangkat | Membutuhkan perangkat/emulator dengan kamera aktif |
| TC-10 | Pindai | Izin kamera ditolak | 1. Buka tab Pindai<br>2. Tolak izin kamera | Menampilkan pesan agar mengaktifkan kamera melalui Pengaturan. | Perlu Uji Perangkat | Membutuhkan dialog izin OS Android |
| TC-11 | Pindai | Ambil Foto | 1. Buka tab Pindai<br>2. Arahkan ke objek<br>3. Tekan tombol ambil foto bulat | Menangkap gambar dan otomatis beralih ke layar Hasil. | Perlu Uji Perangkat | Logika crop & post-process lolos di `scan_image_cropper_test.dart` & `yolo_postprocess_test.dart` |
| TC-12 | Pindai | Pilih dari Galeri | 1. Buka tab Pindai<br>2. Tekan ikon Galeri<br>3. Pilih gambar | Beralih ke layar Hasil dengan gambar terpilih. | Perlu Uji Perangkat | Membutuhkan galeri OS Android |
| TC-13 | Pindai | Kontrol Flash | 1. Buka tab Pindai<br>2. Tekan ikon Flash | Status Flash kamera berubah (nyala/mati). | Perlu Uji Perangkat | Membutuhkan hardware flash di perangkat fisik |
| TC-14 | Hasil | Layar Hasil (Yakin — Organik, Anorganik, B3) | 1. Lakukan pemindaian (Kardus, Biologis, Baterai B3) | Menampilkan gambar, kategori, sub-kategori, confidence, poin, dan chip B3 khusus baterai. | **Lulus (Otomatis)** | `test/features/result/presentation/result_screen_test.dart` (navigasi ke Panduan terdampak **DEF-02**) |
| TC-15 | Hasil | Layar Hasil (Tidak Yakin) | 1. Lakukan pemindaian dengan confidence < 60% | Muncul banner peringatan hasil kurang yakin (`Mungkin: ...`) dan tombol `Pindai Ulang`. | **Lulus (Otomatis)** | `test/features/result/presentation/result_screen_test.dart` |
| TC-16 | Riwayat | Daftar Riwayat, Filter & Pencarian | 1. Lakukan beberapa scan<br>2. Buka Beranda > Riwayat<br>3. Filter kategori/sub-kategori & cari | Menampilkan daftar riwayat terbaru, filter kategori & sub-kategori bekerja, pencarian cocok. | **Lulus (Otomatis)** | `test/features/history/presentation/history_screen_test.dart` & `guest_history_repository_test.dart` |
| TC-17 | Riwayat | Hapus item, Undo, dan isolasi riwayat per akun | 1. Hapus item riwayat lalu Undo<br>2. Pindah akun & cek riwayat | Item dapat dihapus/dipulihkan, data antar akun tidak tercampur. | **Lulus (Otomatis)** | `test/features/history/domain/history_repository_per_account_test.dart` |
| TC-18 | Profil | Foto Profil, Crop Avatar & Statistik | 1. Buka tab Profil<br>2. Lihat statistik donat & ubah/hapus foto profil | Menampilkan statistik kategori & opsi foto profil (terbuka mulai Level 2). | **Gagal (Regresi)** | `avatar_cropper_test.dart`, `avatar_service_test.dart`, `donut_data_test.dart` **Lulus**; widget `profile_screen_test.dart` terdampak **DEF-01** |
| TC-19 | Gamifikasi | Misi Harian/Mingguan & Koleksi Lencana | 1. Buka Profil > Misi & Lencana<br>2. Klaim misi selesai & buka tab Koleksi Badge | Progres misi mengikuti riwayat, hadiah poin dapat diklaim, tab Koleksi Badge tampil. | **Lulus (Otomatis)** | `test/features/gamification/presentation/mission_screen_test.dart` & `mission_service_test.dart` |
| TC-20 | Gamifikasi | Detail Lencana (Terbuka & Terkunci) | 1. Di tab Lencana, tekan salah satu badge | Muncul *bottom sheet* informasi progres target dan tombol `Pindai Sekarang`. | **Lulus (Otomatis)** | `test/features/gamification/presentation/mission_screen_test.dart` |
| TC-21 | Gamifikasi | Saklar `gamificationEnabled` | 1. Atur `gamificationEnabled = false` pada konfigurasi | Seluruh elemen gamifikasi disembunyikan dari UI. | Perlu Uji Manual | Nilai bersifat `const`, perlu pengujian perubahan build manual |
| TC-22 | UI/UX | Orientasi *Portrait* Terkunci | 1. Putar fisik perangkat ke mode *Landscape* | Layar tetap dalam mode *Portrait*. | Perlu Uji Perangkat | Diatur via `SystemChrome.setPreferredOrientations` di `lib/main.dart` |
| TC-23 | Autentikasi | Pendaftaran Akun Baru (Register) | 1. Dari Login tekan "Daftar"<br>2. Validasi form kosong/email salah/sandi < 8 karakter | Validasi form pendaftaran berjalan dengan benar. | **Lulus (Otomatis)** | `test/features/auth/presentation/register_screen_test.dart` |
| TC-24 | Gamifikasi | Kurva Level Progresif (Lv 1–50), Poin & Streak | 1. Hitung poin scan harian, login harian, streak, dan kenaikan level | Rumus EXP `5 × (10 + L + ⌊L/10⌋)` mencapai Lv 50 di 11.075 poin; streak & badge login 7 hari akurat. | **Gagal (Regresi)** | `points_policy_test.dart`, `progress_calculator_test.dart`, `streak_update_test.dart`, `daily_login_reward_service_test.dart` **Lulus**; `level_sync_and_card_test.dart` terdampak **DEF-01** & **DEF-03** |
| TC-25 | Kustomisasi Profil | Border Pemula (3 syarat), Banner Eksklusif (Lv 50 / Streak 60), & Title | 1. Buka Profil > Kustomisasi Profil<br>2. Uji kondisi terkunci, auto-unlock, equip & unequip | Logika unlock, equip, unequip, dan Live Preview bekerja sesuai aturan. | **Gagal (Regresi)** | Domain `profile_customization_test.dart` **Lulus (100%)**; UI `profile_customization_screen_test.dart` terdampak **DEF-01** |
| TC-26 | Voucher | Penukaran Poin ke Voucher & Riwayat Voucher | 1. Buka Beranda > Voucher<br>2. Tukar poin dengan voucher yang tersedia | Poin berkurang sesuai harga voucher dan kode voucher tersimpan di Firestore. | Belum diuji otomatis | Fitur baru (`features/voucher`, coverage 2,2%), perlu penambahan unit/widget test |

---

## 4. Pengujian End-to-End Android (`integration_test`)

Pengujian otomatis pada aplikasi nyata (padanan Espresso) tersedia di `integration_test/app_e2e_test.dart`:

| ID | Skenario E2E | Alur yang Diuji di Aplikasi Nyata | Kebutuhan Koneksi | Status |
|---|---|---|---|---|
| E2E-01 | Validasi Form Login & Navigasi Daftar | Submit form kosong → cek pesan error → isi email tidak valid → buka halaman `Daftar Akun` → kembali ke Login | Offline | Siap dijalankan di Android |
| E2E-02 | Alur Lengkap Mode Tamu | `Masuk Sebagai Tamu` → `Beranda` → `Riwayat` → `Profil` (`Tamu`) → `Misi & Lencana` → `Kustomisasi Profil` (tab `Border`, `Banner`, `Title`) → `Keluar` ke Login | Offline | Siap dijalankan di Android |
| E2E-03 | Login Akun Demo Firebase | Login dengan `kel5pbl@gmail.com` → masuk `Beranda` → verifikasi email di `Profil` → `Keluar` kembali ke Login | Online (Firebase Auth) | Siap dijalankan di Android |

---

## 5. Pengujian Model ML (YOLOv8n TFLite)

Model YOLOv8n TFLite (`assets/models/pilahin_yolov8n.tflite`) sudah terintegrasi. Logika *post-processing* deteksi (NMS, konversi *bounding box*, pemetaan 12 kelas sampah) sudah **Lulus (Otomatis)** pada `test/features/scan/data/yolo_postprocess_test.dart`. Pengujian inferensi langsung di perangkat Android:

| ID | Modul | Skenario | Hasil yang Diharapkan | Status |
|---|---|---|---|---|
| ML-01 | Model | Akurasi klasifikasi botol plastik | Prediksi "Anorganik" (Plastik) dengan confidence > 60% | Siap diuji di perangkat |
| ML-02 | Model | Waktu respons inferensi model | Klasifikasi selesai di bawah 1,5 detik | Siap diuji di perangkat |

---

## 6. Laporan Temuan Regresi (*Defect Report*)

Hasil eksekusi pengujian otomatis (`flutter test --coverage`) mendeteksi **25 kasus uji gagal** yang semuanya bersumber dari **3 akar masalah** setelah integrasi fitur terbaru (Voucher, Video YouTube Panduan, dan pembaruan UI `LevelCard`):

| ID Defect | Severity | Lokasi Sumber | Dampak | Akar Masalah | Saran Perbaikan |
|---|---|---|---|---|---|
| **DEF-01** | Tinggi (*High*) | `lib/features/voucher/presentation/voucher_provider.dart` (baris 13–21) | 13 tes gagal (`home_screen_test`, `level_sync_and_card_test`, `profile_customization_screen_test`, `profile_screen_test`, `app_flow_test`) | `voucherRepositoryProvider` langsung memanggil `firebaseFirestoreProvider` untuk user non-tamu tanpa memeriksa `Firebase.apps.isEmpty`, sehingga melempar `[core/no-app]` saat pengujian offline/widget test. | Tambahkan pengecekan `\|\| Firebase.apps.isEmpty` (mengikuti pola yang sudah diterapkan di `profile_customization_provider.dart`). |
| **DEF-02** | Sedang (*Medium*) | `lib/features/result/presentation/widgets/guidance_video_card.dart` (baris 38–42) | 11 tes gagal (`guidance_screen_test`, `result_screen_test`, `app_flow_test`) | `YoutubePlayerController.fromVideoId` diinisialisasi langsung tanpa memeriksa apakah `WebViewPlatform.instance != null`, sehingga gagal saat dijalankan di lingkungan headless widget test. | Cek ketersediaan `WebViewPlatform.instance` sebelum membuat `YoutubePlayerController` (tampilkan *fallback* tautan YouTube jika WebView tidak tersedia) atau sediakan stub di lingkungan test. |
| **DEF-03** | Rendah (*Low*) | `lib/features/home/presentation/widgets/level_card.dart` (baris 319) & `test/features/home/presentation/level_sync_and_card_test.dart` (baris 98) | 1 tes gagal (`LevelCard max level`) | Label sisi kanan pada `LevelCard` diubah dari `'Level Maksimal'` menjadi `'Maksimal'`, namun ekspektasi pada file unit/widget test belum disesuaikan. | Perbarui ekspektasi di `level_sync_and_card_test.dart` menjadi `find.text('Maksimal')` agar sinkron dengan desain UI terbaru. |

---

## 7. Kompatibilitas Android

| Perangkat | Versi Android | Ukuran Layar | Hasil | Catatan |
|---|---|---|---|---|
| Emulator Pixel 7 | 14.0 | 1080 × 2400 | Belum diuji | Target uji E2E & ML |
| Infinix X6857 (Perangkat Fisik) | Android | — | Belum diuji E2E | Pernah digunakan untuk `flutter run` |

---

## 8. Panduan Menjalankan Pengujian

1. **Menjalankan seluruh Unit & Widget Test (`flutter_test`):**
   ```powershell
   flutter test
   ```
2. **Menjalankan Unit & Widget Test beserta Code Coverage:**
   ```powershell
   flutter test --coverage
   ```
   Hasil laporan baris teruji tersimpan di `coverage/lcov.info`.
3. **Menjalankan Pengujian E2E (`integration_test`) di HP / Emulator Android:**
   Pastikan perangkat/emulator Android terhubung (`flutter devices`), lalu jalankan:
   ```powershell
   flutter test integration_test/app_e2e_test.dart
   ```
4. **Analisis Statis Kode:**
   ```powershell
   flutter analyze
   ```
