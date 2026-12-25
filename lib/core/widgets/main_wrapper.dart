import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:async';

import '../constants/app_constants.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/gamification/data/daily_login_reward_service.dart';
import '../../features/gamification/presentation/gamification_provider.dart';
import '../../features/gamification/presentation/user_progress_provider.dart';
import '../../features/gamification/presentation/widgets/daily_reward_dialog.dart';
import '../../features/profile/domain/profile_customization.dart';
import '../../features/profile/presentation/profile_customization_provider.dart';

class CurrentBottomNavIndex extends Notifier<int> {
  @override
  int build() => 0;

  void setIndex(int index) {
    state = index;
  }
}

final currentBottomNavIndexProvider =
    NotifierProvider<CurrentBottomNavIndex, int>(CurrentBottomNavIndex.new);

class MainWrapper extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const MainWrapper({super.key, required this.navigationShell});

  @override
  ConsumerState<MainWrapper> createState() => _MainWrapperState();
}

class _MainWrapperState extends ConsumerState<MainWrapper> {
  DateTime? _lastPressedAt;
  bool _loginRewardChecked = false;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkDailyReward());
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkDailyReward() async {
    if (_loginRewardChecked) return;
    _loginRewardChecked = true;

    final user = ref.read(authControllerProvider).value;
    if (user == null) return;

    final prefs = ref.read(sharedPreferencesProvider);
    final reward = await DailyLoginRewardService(prefs)
        .claimIfEligible(user.id);

    if (!mounted || !reward.claimed) return;

    ref.invalidate(userProgressProvider);
    ref.invalidate(badgesProvider);

    // Tampilkan dialog saat badge streak login 7 hari terbuka.
    // Hadiah poin harian biasa diklaim otomatis agar tidak mengganggu alur.
    if (reward.badgeAwarded) {
      await DailyRewardDialog.show(context, reward);
    }
  }

  void _showCosmeticUnlockToast(List<CosmeticUnlockEvent> events) {
    if (!mounted || events.isEmpty) return;
    final primary = events.first;
    final label = events.length == 1
        ? primary.message
        : '${primary.message} (+${events.length - 1} item lainnya)';

    _toastTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF064E3B),
        duration: const Duration(seconds: 3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFFBBF24),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'Pasang',
          textColor: const Color(0xFFFBBF24),
          onPressed: () {
            try {
              context.push('/profile/kustomisasi');
            } catch (_) {}
          },
        ),
      ),
    );

    final timer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      controller.close();
    });
    _toastTimer = timer;
    controller.closed.whenComplete(timer.cancel);
  }

  void _onTabSelected(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppConstants.gamificationEnabled) {
      ref.listen<AsyncValue<ProfileCustomizationSnapshot>>(
        profileCustomizationProvider,
        (previous, next) {
          final events = next.value?.pendingToasts ?? const [];
          if (events.isEmpty || !mounted) return;
          ref.read(profileCustomizationProvider.notifier).consumePendingToasts();
          _showCosmeticUnlockToast(events);
        },
      );
    }

    final currentIndex = widget.navigationShell.currentIndex;

    // Update provider when navigationShell.currentIndex changes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(currentBottomNavIndexProvider) != currentIndex) {
        ref.read(currentBottomNavIndexProvider.notifier).setIndex(currentIndex);
      }
    });

    final isScanActive = currentIndex == 1;
    // Sembunyikan seluruh menu bar bawah saat berada di alur Pindai
    // (Pindai, Hasil, dan Panduan) agar tampilan lebih bersih.
    final showBottomNav = !isScanActive;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (currentIndex != 0) {
          widget.navigationShell.goBranch(0);
          return;
        }

        final now = DateTime.now();
        if (_lastPressedAt == null ||
            now.difference(_lastPressedAt!) > const Duration(seconds: 2)) {
          _lastPressedAt = now;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tekan sekali lagi untuk keluar'),
              duration: Duration(seconds: 2),
            ),
          );
          return;
        }

        SystemNavigator.pop();
      },
      child: Scaffold(
        body: widget.navigationShell,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
        floatingActionButton: showBottomNav
            ? Container(
                width: 58,
                height: 58,
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: isScanActive
                          ? const Color(0xFF047857).withValues(alpha: 0.5)
                          : const Color(0xFF10B981).withValues(alpha: 0.38),
                      blurRadius: 14,
                      spreadRadius: isScanActive ? 3 : 1,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: FloatingActionButton(
                  heroTag: 'mainDockedScanFab',
                  onPressed: () => _onTabSelected(1),
                  elevation: 0,
                  highlightElevation: 0,
                  backgroundColor: Colors.transparent,
                  shape: const CircleBorder(),
                  child: Ink(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isScanActive
                            ? [const Color(0xFF047857), const Color(0xFF065F46)]
                            : [
                                const Color(0xFF10B981),
                                const Color(0xFF059669),
                              ],
                      ),
                      border: Border.all(color: Colors.white, width: 2.5),
                    ),
                    child: const Icon(
                      Icons.crop_free,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              )
            : null,
        bottomNavigationBar: showBottomNav
            ? BottomAppBar(
                shape: const CircularNotchedRectangle(),
                notchMargin: 8.0,
                color: Colors.white,
                elevation: 12,
                shadowColor: Colors.black.withValues(alpha: 0.15),
                padding: EdgeInsets.zero,
                child: BottomNavigationBar(
                  currentIndex: currentIndex,
                  selectedItemColor: const Color(0xFF059669),
                  unselectedItemColor: Colors.grey.shade500,
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  type: BottomNavigationBarType.fixed,
                  onTap: _onTabSelected,
                  items: const [
                    BottomNavigationBarItem(
                      icon: Icon(Icons.home_outlined),
                      activeIcon: Icon(Icons.home),
                      label: 'Beranda',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.crop_free, color: Colors.transparent),
                      activeIcon: Icon(
                        Icons.crop_free,
                        color: Colors.transparent,
                      ),
                      label: 'Pindai',
                    ),
                    BottomNavigationBarItem(
                      icon: Icon(Icons.person_outline),
                      activeIcon: Icon(Icons.person),
                      label: 'Profil',
                    ),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}
