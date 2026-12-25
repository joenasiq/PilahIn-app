import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pilahin_app/app.dart';
import 'package:pilahin_app/core/constants/app_constants.dart';
import 'package:pilahin_app/features/auth/presentation/auth_controller.dart';

/// Pengujian End-to-End (E2E) pada perangkat/emulator Android nyata
/// menggunakan `integration_test` (padanan resmi Espresso untuk Flutter).
///
/// Cara menjalankan:
/// 1. Sambungkan HP Android (USB Debugging aktif) atau jalankan Emulator.
/// 2. Jalankan di terminal:
///    `flutter test integration_test/app_e2e_test.dart`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;

  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    prefs = await SharedPreferences.getInstance();
  });

  /// Pastikan setiap skenario dimulai dalam kondisi belum login (bersih).
  Future<void> resetSession() async {
    if (FirebaseAuth.instance.currentUser != null) {
      await FirebaseAuth.instance.signOut();
    }
    await prefs.remove(AppConstants.keyUserSession);
    await prefs.remove(AppConstants.keyIsGuest);
    await prefs.remove(AppConstants.keyUserId);
  }

  /// Tunggu hingga [finder] muncul di layar (tahan terhadap jeda animasi/jaringan).
  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 300));
        return;
      }
    }
    fail('Timeout menunggu widget muncul: $finder');
  }

  /// Meluncurkan aplikasi utuh dari awal hingga halaman Login siap.
  Future<void> launchAppToLogin(WidgetTester tester) async {
    await resetSession();
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const App(),
      ),
    );
    await pumpUntilFound(tester, find.text('Masuk Sebagai Tamu'));
  }

  /// Helper untuk menutup keyboard virtual bila sedang terbuka.
  Future<void> dismissKeyboard(WidgetTester tester) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Helper untuk keluar akun dari halaman Profil kembali ke halaman Login.
  Future<void> logoutFromProfile(WidgetTester tester) async {
    final logoutFinder = find.text('Keluar').last;
    await tester.scrollUntilVisible(
      logoutFinder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(logoutFinder);
    await pumpUntilFound(tester, find.text('Keluar dari akun?'));

    await tester.tap(find.text('Keluar').last);
    await pumpUntilFound(tester, find.text('Masuk Sebagai Tamu'));
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('PilahIn End-to-End (E2E) Tests', () {
    testWidgets(
      'E2E-01: Validasi form login kosong, format email salah, & buka layar Daftar',
      (tester) async {
        await launchAppToLogin(tester);

        // 1. Klik Masuk saat form kosong -> muncul pesan validasi.
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();
        expect(find.text('Email wajib diisi'), findsOneWidget);
        expect(find.text('Kata sandi wajib diisi'), findsOneWidget);

        // 2. Masukkan format email salah -> muncul pesan format tidak valid.
        await tester.enterText(
          find.byType(TextFormField).first,
          'bukan-email',
        );
        await tester.enterText(find.byType(TextFormField).last, '123456');
        await dismissKeyboard(tester);
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();
        expect(find.text('Format email tidak valid'), findsOneWidget);

        // 3. Buka halaman Daftar lalu kembali ke Login.
        await tester.tap(find.text('Daftar'));
        await pumpUntilFound(tester, find.text('Daftar Akun'));
        expect(find.text('Daftar Akun'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await pumpUntilFound(tester, find.text('Masuk Sebagai Tamu'));
      },
    );

    testWidgets(
      'E2E-02: Alur Mode Tamu -> Beranda -> Riwayat -> Profil -> Misi -> Kustomisasi -> Keluar',
      (tester) async {
        await launchAppToLogin(tester);

        // 1. Masuk sebagai Tamu -> tiba di Beranda.
        await tester.tap(find.text('Masuk Sebagai Tamu'));
        await pumpUntilFound(tester, find.text('Pindai Sekarang'));
        expect(find.text('Beranda'), findsWidgets);

        // 2. Buka halaman Riwayat lalu kembali ke Beranda.
        await tester.tap(find.text('Riwayat'));
        await pumpUntilFound(tester, find.text('Riwayat Pemindaian'));
        expect(find.text('Riwayat Pemindaian'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await pumpUntilFound(tester, find.text('Pindai Sekarang'));

        // 3. Pindah ke tab Profil.
        await tester.tap(find.byIcon(Icons.person_outline));
        await pumpUntilFound(tester, find.text('Misi & Lencana'));
        expect(find.text('Tamu'), findsWidgets);

        // 4. Buka Misi & Lencana, ganti ke tab Koleksi Badge, lalu kembali.
        final misiMenu = find.text('Misi & Lencana');
        await tester.scrollUntilVisible(
          misiMenu,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(misiMenu);
        await pumpUntilFound(tester, find.text('Koleksi Badge'));
        expect(find.text('Misi Aktif'), findsOneWidget);

        await tester.tap(find.text('Koleksi Badge'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Koleksi Anda'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await pumpUntilFound(tester, find.text('Kustomisasi Profil'));

        // 5. Buka Kustomisasi Profil, cek Live Preview & 3 tab, lalu kembali.
        final kustomisasiMenu = find.text('Kustomisasi Profil');
        await tester.scrollUntilVisible(
          kustomisasiMenu,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(kustomisasiMenu);
        await pumpUntilFound(tester, find.text('Live Preview'));
        expect(find.text('Border'), findsOneWidget);
        expect(find.text('Banner'), findsOneWidget);
        expect(find.text('Title'), findsOneWidget);

        await tester.tap(find.text('Banner'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Aurora Ekosistem'), findsWidgets);

        await tester.tap(find.text('Title'));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Tanpa Gelar'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await pumpUntilFound(tester, find.text('Tamu'));

        // 6. Keluar dari mode tamu kembali ke halaman Login.
        await logoutFromProfile(tester);
      },
    );

    testWidgets(
      'E2E-03: Login Akun Demo Firebase -> Beranda -> Profil -> Keluar',
      (tester) async {
        // Membutuhkan koneksi internet dan akun demo terdaftar di Firebase Auth.
        await launchAppToLogin(tester);

        await tester.enterText(
          find.byType(TextFormField).first,
          AppConstants.demoEmail,
        );
        await tester.enterText(
          find.byType(TextFormField).last,
          AppConstants.demoPassword,
        );
        await dismissKeyboard(tester);

        await tester.tap(find.text('Masuk'));
        await pumpUntilFound(
          tester,
          find.text('Pindai Sekarang'),
          timeout: const Duration(seconds: 20),
        );
        expect(find.text('Beranda'), findsWidgets);

        // Pindah ke tab Profil dan pastikan email akun demo tampil.
        await tester.tap(find.byIcon(Icons.person_outline));
        await pumpUntilFound(tester, find.text(AppConstants.demoEmail));
        expect(find.text(AppConstants.demoEmail), findsOneWidget);

        // Logout kembali ke Login.
        await logoutFromProfile(tester);
      },
    );
  });
}
