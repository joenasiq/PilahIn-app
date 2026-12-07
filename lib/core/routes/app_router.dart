import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../widgets/main_wrapper.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/splash/presentation/splash_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/scan/presentation/scan_screen.dart';
import '../../features/result/presentation/result_screen.dart';
import '../../features/result/presentation/guidance_screen.dart';
import '../../features/history/presentation/history_screen.dart';
import '../../features/scan/domain/classification_result.dart';
import '../../features/gamification/presentation/mission_screen.dart';
import '../../features/profile/presentation/profile_customization_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/voucher/presentation/voucher_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final _homeNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'home');
final _scanNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'scan');
final _profileNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'profile');

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;
  RouterNotifier(this._ref) {
    _ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final notifier = RouterNotifier(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final isSplash = state.matchedLocation == '/splash';

      // Di halaman splash awal, tunggu hingga pengecekan sesi selesai
      if (isSplash) {
        if (authState.isLoading) {
          return null;
        }
        return (authState.value != null) ? '/home' : '/login';
      }

      final isAuth = authState.value != null;
      final isAuthRoute =
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      // Jika belum login dan tidak sedang di halaman login/daftar, arahkan ke login
      if (!isAuth && !isAuthRoute) {
        return '/login';
      }

      // Jika sudah login tapi masih di halaman login/daftar, arahkan ke home
      if (isAuth && isAuthRoute) {
        return '/home';
      }

      return null;
    },
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Error')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Halaman tidak ditemukan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => context.go('/home'),
              child: const Text('Ke Beranda'),
            ),
          ],
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // Rute dengan bottom nav
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainWrapper(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeNavigatorKey,
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'riwayat', // /home/riwayat
                    builder: (context, state) => const HistoryScreen(),
                  ),
                  GoRoute(
                    path: 'voucher', // /home/voucher
                    builder: (context, state) => const VoucherScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _scanNavigatorKey,
            routes: [
              GoRoute(
                path: '/scan',
                builder: (context, state) => const ScanScreen(),
                routes: [
                  GoRoute(
                    path: 'hasil', // /scan/hasil
                    builder: (context, state) {
                      final imagePath = state.extra as String?;
                      return ResultScreen(imagePath: imagePath);
                    },
                  ),
                  GoRoute(
                    path: 'panduan', // /scan/panduan
                    builder: (context, state) {
                      final result = state.extra as ClassificationResult?;
                      return GuidanceScreen(result: result);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'misi', // /profile/misi
                    builder: (context, state) => const MissionScreen(),
                  ),
                  GoRoute(
                    path: 'kustomisasi', // /profile/kustomisasi
                    builder: (context, state) =>
                        const ProfileCustomizationScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
