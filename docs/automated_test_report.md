# Dokumentasi & Laporan Pengujian Otomatis PilahIn

Dokumen ini memuat strategi pengujian perangkat lunak, hasil eksekusi pengujian otomatis (*unit*, *widget*, dan *end-to-end*), ringkasan *code coverage*, daftar kasus uji fungsional, serta catatan temuan *defect* yang berhasil diperbaiki untuk kebutuhan Penjaminan Mutu Perangkat Lunak (PMPL).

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

**Tanggal Eksekusi Terbaru:** 14 Desember 2026  
**Perintah:** `flutter test --coverage` & `flutter test integration_test/app_e2e_test.dart`

| Metrik | Hasil |
|---|---|
| Total File Unit & Widget Test (`test/`) | 37 file |
| Total Skenario Unit & Widget Test (`test/`) | **249 skenario** |
| Status Unit & Widget Test | **249 Lulus / 0 Gagal (100% PASS)** |
| Total Skenario End-to-End (`integration_test/app_e2e_test.dart`) | **3 skenario** (`E2E-01` s.d. `E2E-03`) |
| Status E2E di Perangkat Android Fisik | **3 Lulus / 0 Gagal (100% PASS)** |
| **Total Code Coverage** | **67,51%** (4.901 / 7.260 baris kode tereksekusi) |

### Rincian Code Coverage per Modul

| Modul | Jumlah File | Baris Teruji / Total | Persentase |
|---|---:|---:|---:|
| `features/splash` | 1 | 10 / 10 | 100,0% |
| `features/profile` | 12 | 1.630 / 1.980 | 82,3% |
| `features/result` | 9 | 792 / 969 | 81,7% |
| `features/home` | 12 | 389 / 512 | 76,0% |
| `features/gamification` | 30 | 893 / 1.212 | 73,7% |
| `features/history` | 6 | 394 / 706 | 55,8% |
| `features/scan` | 9 | 388 / 776 | 50,0% |
| `features/auth` | 6 | 200 / 431 | 46,4% |
| `features/voucher` *(fitur baru)* | 4 | 8 / 405 | 2,0% |
| `core/*` & `lib/app.dart` | 13 | 197 / 259 | 76,1% |
| **Total Keseluruhan** | **102** | **4.901 / 7.260** | **67,51%** |

> **Catatan:** Modul `features/voucher` baru ditambahkan di akhir iterasi sehingga belum memiliki unit/widget test tersendiri (coverage 2,0%). Penambahan pengujian khusus fitur voucher menjadi prioritas pengembangan lanjut untuk mendorong total coverage melampaui 70%.

---

## 3. Daftar Kasus Uji Fungsional

*(Daftar skenario manual lengkap tim juga tersedia pada file `docs/PilahIn_TC-TS.xlsx`.)*

| ID | Modul | Skenario | Langkah | Hasil yang Diharapkan | Status | Referensi / Catatan |
|---|---|---|---|---|---|---|
| TC-01 | Autentikasi | Login dengan kredensial benar | 1. Buka aplikasi<br>2. Masukkan `kel5pbl@gmail.com` dan `Pilahin123`<br>3. Tekan "Masuk" | Berhasil login dan masuk ke Beranda. | **Lulus (E2E & Otomatis)** | `E2E-03` (`integration_test/app_e2e_test.dart`) & `app_flow_test.dart` |
| TC-02 | Autentikasi | Login dengan kredensial salah | 1. Buka aplikasi<br>2. Masukkan email salah dan sandi sembarang<br>3. Tekan "Masuk" | Tampil notifikasi pesan error autentikasi. | Perlu Uji Perangkat | Membutuhkan respons langsung Firebase Auth di Android |
| TC-03 | Autentikasi | Validasi form login kosong & format salah | 1. Buka aplikasi<br>2. Kosongkan email/password atau isi format salah<br>3. Tekan "Masuk" | Form menampilkan teks peringatan validasi (`Email wajib diisi`, `Kata sandi wajib diisi`, `Format email tidak valid`). | **Lulus (E2E & Otomatis)** | `test/features/auth/presentation/login_screen_test.dart` & `E2E-01` |
| TC-04 | Autentikasi | Masuk sebagai tamu | 1. Buka aplikasi<br>2. Tekan "Masuk Sebagai Tamu" | Masuk ke Beranda dengan mode tamu (profil menampilkan status Tamu). | **Lulus (E2E & Otomatis)** | `test/integration/app_flow_test.dart` (Alur 1) & `E2E-02` |
| TC-05 | Autentikasi | Sesi tersimpan (Persistensi) | 1. Login berhasil<br>2. Tutup aplikasi paksa (*kill*)<br>3. Buka aplikasi kembali | Langsung diarahkan ke Beranda tanpa login ulang. | Perlu Uji Perangkat | Perlu uji *cold restart* di perangkat Android |
| TC-06 | Profil | Keluar akun (Logout) | 1. Buka tab Profil<br>2. Tekan "Keluar"<br>3. Konfirmasi dialog `Keluar dari akun?` | Sesi dihapus, pengguna diarahkan ke layar Login tanpa error. | **Lulus (E2E & Otomatis)** | `app_flow_test.dart`, `profile_screen_test.dart`, `E2E-02`, & `E2E-03` |
| TC-07 | Navigasi | Navigasi Bottom Tab | 1. Di Beranda, tekan tab Pindai, lalu tab Profil, lalu Beranda | Layar berpindah sesuai tab tanpa error, *state* terjaga. | **Lulus (Otomatis)** | `test/features/home/presentation/home_screen_test.dart` |
| TC-08 | Navigasi | Perilaku tombol Back sistem | 1. Di tab Pindai/Profil, tekan Back sistem (Android) | Kembali ke tab Beranda. Jika di Beranda, tekan 2x untuk keluar. | **Lulus (Otomatis)** | `test/integration/system_back_navigation_test.dart` & `app_flow_test.dart` |
| TC-09 | Pindai | Izin kamera diizinkan | 1. Buka tab Pindai (pertama kali)<br>2. Izinkan akses kamera | Kamera langsung terbuka dan menampilkan *preview*. | Perlu Uji Perangkat | Membutuhkan perangkat/emulator dengan kamera aktif |
| TC-10 | Pindai | Izin kamera ditolak | 1. Buka tab Pindai<br>2. Tolak izin kamera | Menampilkan pesan agar mengaktifkan kamera melalui Pengaturan. | Perlu Uji Perangkat | Membutuhkan dialog izin OS Android |
| TC-11 | Pindai | Ambil Foto | 1. Buka tab Pindai<br>2. Arahkan ke objek<br>3. Tekan tombol ambil foto bulat | Menangkap gambar dan otomatis beralih ke layar Hasil. | Perlu Uji Perangkat | Logika crop & post-process lolos di `scan_image_cropper_test.dart` & `yolo_postprocess_test.dart` |
| TC-12 | Pindai | Pilih dari Galeri | 1. Buka tab Pindai<br>2. Tekan ikon Galeri<br>3. Pilih gambar | Beralih ke layar Hasil dengan gambar terpilih. | Perlu Uji Perangkat | Membutuhkan galeri OS Android |
| TC-13 | Pindai | Kontrol Flash | 1. Buka tab Pindai<br>2. Tekan ikon Flash | Status Flash kamera berubah (nyala/mati). | Perlu Uji Perangkat | Membutuhkan hardware flash di perangkat fisik |
| TC-14 | Hasil | Layar Hasil (Yakin — Organik, Anorganik, B3) & Panduan | 1. Lakukan pemindaian (Kardus, Biologis, Baterai B3)<br>2. Buka Panduan Lengkap | Menampilkan kategori, sub-kategori, confidence, poin, chip B3, video YouTube panduan, serta tips pengolahan. | **Lulus (Otomatis)** | `result_screen_test.dart`, `guidance_screen_test.dart`, & `app_flow_test.dart` |
| TC-15 | Hasil | Layar Hasil (Tidak Yakin) | 1. Lakukan pemindaian dengan confidence < 60% | Muncul banner peringatan hasil kurang yakin (`Mungkin: ...`) dan tombol `Pindai Ulang`. | **Lulus (Otomatis)** | `test/features/result/presentation/result_screen_test.dart` |
| TC-16 | Riwayat | Daftar Riwayat, Filter & Pencarian | 1. Lakukan beberapa scan<br>2. Buka Beranda > Riwayat<br>3. Filter kategori/sub-kategori & cari | Menampilkan daftar riwayat terbaru, filter kategori & sub-kategori bekerja, pencarian cocok. | **Lulus (E2E & Otomatis)** | `history_screen_test.dart`, `guest_history_repository_test.dart`, & `E2E-02` |
| TC-17 | Riwayat | Hapus item, Undo, dan isolasi riwayat per akun | 1. Hapus item riwayat lalu Undo<br>2. Pindah akun & cek riwayat | Item dapat dihapus/dipulihkan, data antar akun tidak tercampur. | **Lulus (Otomatis)** | `test/features/history/domain/history_repository_per_account_test.dart` |
| TC-18 | Profil | Foto Profil, Crop Avatar & Statistik | 1. Buka tab Profil<br>2. Lihat statistik donat & ubah/hapus foto profil | Menampilkan statistik kategori, rincian sub-kategori, dan opsi foto profil (terbuka mulai Level 2). | **Lulus (Otomatis)** | `profile_screen_test.dart`, `avatar_cropper_test.dart`, `avatar_service_test.dart`, `donut_data_test.dart` |
| TC-19 | Gamifikasi | Misi Harian/Mingguan & Koleksi Lencana | 1. Buka Profil > Misi & Lencana<br>2. Klaim misi selesai & buka tab Koleksi Badge | Progres misi mengikuti riwayat, hadiah poin dapat diklaim, tab Koleksi Badge tampil. | **Lulus (E2E & Otomatis)** | `mission_screen_test.dart`, `mission_service_test.dart`, & `E2E-02` |
| TC-20 | Gamifikasi | Detail Lencana (Terbuka & Terkunci) | 1. Di tab Lencana, tekan salah satu badge | Muncul *bottom sheet* informasi progres target dan tombol `Pindai Sekarang`. | **Lulus (Otomatis)** | `mission_screen_test.dart` & `app_flow_test.dart` (Alur 3) |
| TC-21 | Gamifikasi | Saklar `gamificationEnabled` | 1. Atur `gamificationEnabled = false` pada konfigurasi | Seluruh elemen gamifikasi disembunyikan dari UI. | Perlu Uji Manual | Nilai bersifat `const`, perlu pengujian perubahan build manual |
| TC-22 | UI/UX | Orientasi *Portrait* Terkunci | 1. Putar fisik perangkat ke mode *Landscape* | Layar tetap dalam mode *Portrait*. | Perlu Uji Perangkat | Diatur via `SystemChrome.setPreferredOrientations` di `lib/main.dart` |
| TC-23 | Autentikasi | Pendaftaran Akun Baru (Register) | 1. Dari Login tekan "Daftar"<br>2. Validasi form kosong/email salah/sandi < 8 karakter | Validasi form pendaftaran berjalan dengan benar. | **Lulus (E2E & Otomatis)** | `register_screen_test.dart`, `app_flow_test.dart` (Alur 5), & `E2E-01` |
| TC-24 | Gamifikasi | Kurva Level Progresif (Lv 1–50), Poin & Streak | 1. Hitung poin scan harian, login harian, streak, dan kenaikan level | Rumus EXP `5 × (10 + L + ⌊L/10⌋)` mencapai Lv 50 di 11.075 poin; streak & badge login 7 hari akurat. | **Lulus (Otomatis)** | `points_policy_test.dart`, `progress_calculator_test.dart`, `streak_update_test.dart`, `daily_login_reward_service_test.dart`, `level_sync_and_card_test.dart` |
| TC-25 | Kustomisasi Profil | Border Pemula (3 syarat), Banner Eksklusif (Lv 50 / Streak 60), & Title | 1. Buka Profil > Kustomisasi Profil<br>2. Uji kondisi terkunci, auto-unlock, equip & unequip | Logika unlock, equip, unequip, dan Live Preview bekerja sesuai aturan. | **Lulus (E2E & Otomatis)** | `profile_customization_test.dart`, `profile_customization_screen_test.dart`, & `E2E-02` |
| TC-26 | Voucher | Penukaran Poin ke Voucher & Riwayat Voucher | 1. Buka Beranda > Voucher<br>2. Tukar poin dengan voucher yang tersedia | Poin berkurang sesuai harga voucher dan kode voucher tersimpan di Firestore. | Belum diuji otomatis | Fitur baru (`features/voucher`, coverage 2,0%), direncanakan untuk iterasi berikutnya |

---

## 4. Pengujian End-to-End Android (`integration_test`)

Pengujian otomatis pada aplikasi nyata (padanan Espresso) tersedia di `integration_test/app_e2e_test.dart` dan telah dieksekusi langsung di perangkat Android fisik:

| ID | Skenario E2E | Alur yang Diuji di Aplikasi Nyata | Koneksi | Hasil |
|---|---|---|---|---|
| E2E-01 | Validasi Form Login & Navigasi Daftar | Submit form kosong → cek pesan error → isi email tidak valid → buka halaman `Daftar Akun` → kembali ke Login | Offline | **Lulus** |
| E2E-02 | Alur Lengkap Mode Tamu | `Masuk Sebagai Tamu` → `Beranda` → `Riwayat` → `Profil` (`Tamu`) → `Misi & Lencana` → `Kustomisasi Profil` (tab `Border`, `Banner`, `Title`) → `Keluar` ke Login | Offline | **Lulus** |
| E2E-03 | Login Akun Demo Firebase | Login dengan `kel5pbl@gmail.com` → masuk `Beranda` → verifikasi email di `Profil` → `Keluar` kembali ke Login | Online (Firebase Auth) | **Lulus** |

---

## 5. Pengujian Model ML (YOLOv8n TFLite)

Model YOLOv8n TFLite terbaru (`assets/models/pilahin_yolov8n.tflite`) sudah terintegrasi. Logika *post-processing* deteksi (NMS, konversi *bounding box*, pemetaan 12 kelas sampah) **Lulus (Otomatis)** pada `test/features/scan/data/yolo_postprocess_test.dart`. Pengujian inferensi langsung di perangkat Android:

| ID | Modul | Skenario | Hasil yang Diharapkan | Status |
|---|---|---|---|---|
| ML-01 | Model | Akurasi klasifikasi botol plastik | Prediksi "Anorganik" (Plastik) dengan confidence > 60% | Uji perangkat fisik |
| ML-02 | Model | Waktu respons inferensi model | Klasifikasi selesai di bawah 1,5 detik | Uji perangkat fisik |

---

## 6. Riwayat Temuan & Perbaikan Defect (*Defect Report PMPL*)

Pengujian otomatis (`flutter test` dan `integration_test`) berhasil mendeteksi **5 defect nyata** sebelum rilis; seluruhnya telah diperbaiki dan diverifikasi ulang (**100% PASS**):

| ID Defect | Sumber Temuan | Severity | Lokasi Sumber | Akar Masalah | Perbaikan & Status |
|---|---|---|---|---|---|
| **DEF-01** | Unit/Widget Test (`flutter test`) | Tinggi (*High*) | `lib/features/voucher/presentation/voucher_provider.dart` | `voucherRepositoryProvider` memanggil `firebaseFirestoreProvider` tanpa mengecek `Firebase.apps.isEmpty`, memicu `[core/no-app]` pada 13 test offline. | Menambahkan guard `\|\| Firebase.apps.isEmpty`. **Selesai & Lulus.** |
| **DEF-02** | Unit/Widget Test (`flutter test`) | Sedang (*Medium*) | `lib/features/result/presentation/widgets/guidance_video_card.dart` | `YoutubePlayerController` diinisialisasi tanpa fallback saat `WebViewPlatform.instance` tidak tersedia, menyebabkan crash di lingkungan headless test. | Menjadikan controller nullable + menangkap error inisialisasi agar otomatis tampil fallback aman (`Tonton di YouTube`). **Selesai & Lulus.** |
| **DEF-03** | Unit/Widget Test (`flutter test`) | Rendah (*Low*) | `test/features/home/presentation/level_sync_and_card_test.dart`, `home_screen_test.dart`, `profile_screen_test.dart`, `guidance_screen_test.dart`, `result_screen_test.dart` | Ekspektasi teks pada 6 widget test belum disinkronkan setelah pembaruan UI terbaru (`LevelCard`, `HomeScreen` `dummyBasePoints = 0`, `ProfileScreen`, dan `GuidanceScreen` YouTube). | Menyelaraskan ekspektasi test dengan spesifikasi UI terbaru. **Selesai & Lulus.** |
| **DEF-04** | E2E Android (`E2E-03`) | Sedang (*Medium*) | `lib/core/constants/app_constants.dart` | Konstanta `demoPassword` masih tertulis `'pilahln123'`, tidak cocok dengan akun demo Firebase Auth sebenarnya (`'Pilahin123'`). | Memperbarui `AppConstants.demoPassword` menjadi `'Pilahin123'`. **Selesai & Lulus.** |
| **DEF-05** | E2E Android (`E2E-03`) | Tinggi (*High*) | `lib/features/gamification/presentation/user_progress_provider.dart`, `mission_provider.dart`, `lib/features/home/presentation/home_provider.dart` | Saat pengguna menekan *Keluar* (logout) ketika Firestore masih *loading*, Riverpod 3 membuang `FutureProvider.autoDispose` dan melempar `StateError` (`disposed during loading state`). | Menangani `StateError` saat `!ref.mounted` / dispose selama loading dan menambahkan early return ketika `user == null` di `homeSummaryProvider`. **Selesai & Lulus.** |

---

## 7. Kompatibilitas Android

| Perangkat | Versi Android | Hasil E2E (`integration_test`) | Catatan |
|---|---|---|---|
| Perangkat Android Fisik (USB Debugging) | Android | **3/3 Lulus (100%)** | `E2E-01`, `E2E-02`, `E2E-03` lulus |

---

## 8. Panduan Reproduksi Pengujian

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
