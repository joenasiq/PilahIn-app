import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../home/presentation/home_provider.dart';
import '../data/avatar_service.dart';
import '../domain/profile_customization.dart';
import 'profile_customization_provider.dart';
import 'widgets/profile_cosmetic_widgets.dart';

/// Halaman Kustomisasi Profil dengan Live Preview dan 3 tab:
/// `Border` (bingkai avatar), `Banner` (latar profil), dan `Title` (gelar).
class ProfileCustomizationScreen extends ConsumerStatefulWidget {
  const ProfileCustomizationScreen({super.key});

  @override
  ConsumerState<ProfileCustomizationScreen> createState() =>
      _ProfileCustomizationScreenState();
}

class _ProfileCustomizationScreenState
    extends ConsumerState<ProfileCustomizationScreen> {
  int _selectedTab = 0;

  // Pratinjau sementara untuk item terkunci (hanya untuk visual Live Preview,
  // tidak pernah disimpan sebagai item terpasang).
  String? _lockedPreviewBorderId;
  String? _lockedPreviewBannerId;
  ProfileTitleItem? _lockedPreviewTitle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!AppConstants.gamificationEnabled && mounted) {
        context.go('/profile');
      }
    });
  }

  void _clearLockedPreviews() {
    if (_lockedPreviewBorderId == null &&
        _lockedPreviewBannerId == null &&
        _lockedPreviewTitle == null) {
      return;
    }
    setState(() {
      _lockedPreviewBorderId = null;
      _lockedPreviewBannerId = null;
      _lockedPreviewTitle = null;
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConstants.gamificationEnabled) {
      return const Scaffold();
    }

    final user = ref.watch(authControllerProvider).value;
    final homeSummary = ref.watch(homeSummaryProvider).value;
    final customizationAsync = ref.watch(profileCustomizationProvider);

    final isGuest = user?.isGuest ?? true;
    final displayName = user?.displayName ?? 'Tamu';
    final level = homeSummary?.level ?? 1;
    final levelName = homeSummary?.levelName ?? 'Pemilah Pemula';

    final photoUrl = user?.photoUrl?.trim();
    Uint8List? avatarBytes;
    if (!isGuest &&
        photoUrl != null &&
        photoUrl.isNotEmpty &&
        !photoUrl.startsWith('http')) {
      avatarBytes = ref
          .watch(avatarBytesProvider((userId: user!.id, marker: photoUrl)))
          .value;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF3F7F5),
      appBar: AppBar(
        title: const Text(
          'Kustomisasi Profil',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/profile');
            }
          },
        ),
      ),
      body: customizationAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Gagal memuat data kustomisasi'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref.invalidate(profileCustomizationProvider),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
        data: (snapshot) {
          final previewBorder =
              _lockedPreviewBorderId ?? snapshot.activeBorderId;
          final previewBanner =
              _lockedPreviewBannerId ?? snapshot.activeBannerId;
          final previewTitle = _lockedPreviewTitle ?? snapshot.equippedTitle;
          final isPreviewingLocked =
              _lockedPreviewBorderId != null ||
              _lockedPreviewBannerId != null ||
              _lockedPreviewTitle != null;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: ProfileLivePreviewCard(
                  displayName: displayName,
                  isGuest: isGuest,
                  level: level,
                  levelName: levelName,
                  avatarBytes: avatarBytes,
                  networkPhotoUrl: photoUrl,
                  previewBorderId: previewBorder,
                  previewBannerId: previewBanner,
                  previewTitle: previewTitle,
                  isPreviewingLocked: isPreviewingLocked,
                ),
              ),
              _buildSegmentTabs(),
              const SizedBox(height: 12),
              Expanded(
                child: IndexedStack(
                  index: _selectedTab,
                  children: [
                    _buildBorderTab(snapshot),
                    _buildBannerTab(snapshot),
                    _buildTitleTab(snapshot),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSegmentTabs() {
    const labels = ['Border', 'Banner', 'Title'];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final isSelected = _selectedTab == index;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _clearLockedPreviews();
                setState(() => _selectedTab = index);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryGreen
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey.shade600,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ------------------------------------------------------------------ BORDER

  Widget _buildBorderTab(ProfileCustomizationSnapshot snapshot) {
    final border = kProfileBorders.first;
    final isUnlocked = snapshot.isBeginnerBorderUnlocked;
    final isDefaultEquipped = snapshot.activeBorderId == null;
    final isBeginnerEquipped = snapshot.activeBorderId == border.id;
    final progress = snapshot.borderProgress;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _CosmeticCardShell(
          isSelected: isDefaultEquipped && _lockedPreviewBorderId == null,
          onTap: () async {
            _clearLockedPreviews();
            if (!isDefaultEquipped) {
              await ref
                  .read(profileCustomizationProvider.notifier)
                  .equipBorder(null);
              _showSnack('Border dilepas (kembali ke standar)');
            }
          },
          child: Row(
            children: [
              const ProfileAvatarFrame(
                borderId: null,
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(0xFFECFDF5),
                  child: Icon(Icons.person_outline, color: Color(0xFF059669)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Standar (Tanpa Border Khusus)',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tampilan bingkai avatar default PilahIn.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _EquipStatusButton(
                isUnlocked: true,
                isEquipped: isDefaultEquipped,
                equippedLabel: 'Dipasang',
                equipLabel: 'Pasang',
                onPressed: isDefaultEquipped
                    ? null
                    : () async {
                        _clearLockedPreviews();
                        await ref
                            .read(profileCustomizationProvider.notifier)
                            .equipBorder(null);
                        _showSnack('Border dilepas');
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _CosmeticCardShell(
          isSelected:
              isBeginnerEquipped || _lockedPreviewBorderId == border.id,
          isLocked: !isUnlocked,
          onTap: () {
            if (!isUnlocked) {
              setState(() {
                _lockedPreviewBorderId =
                    _lockedPreviewBorderId == border.id ? null : border.id;
              });
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Opacity(
                    opacity: isUnlocked ? 1.0 : 0.72,
                    child: const ProfileAvatarFrame(
                      borderId: kBeginnerBorderId,
                      crestSize: 15,
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: Color(0xFFECFDF5),
                        child: Icon(
                          Icons.eco_rounded,
                          color: Color(0xFF059669),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                border.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _TagPill(
                              label: border.badgeLabel,
                              bgColor: const Color(0xFFFEF3C7),
                              textColor: const Color(0xFFB45309),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          border.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (!isUnlocked) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lock_rounded,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Syarat Pemula',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${progress.completedCount}/${BorderUnlockProgress.totalRequirements} selesai',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: Color(0xFF059669),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress.ratio,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF059669)),
                  ),
                ),
                const SizedBox(height: 12),
                _RequirementCheckRow(
                  label: 'Login dengan akun terdaftar',
                  isDone: progress.hasLoggedIn,
                ),
                const SizedBox(height: 6),
                _RequirementCheckRow(
                  label: 'Melakukan scan sampah pertama',
                  isDone: progress.hasFirstScan,
                ),
                const SizedBox(height: 6),
                _RequirementCheckRow(
                  label: 'Menyelesaikan daily quest pertama',
                  isDone: progress.hasCompletedDailyQuest,
                ),
                const SizedBox(height: 10),
                Text(
                  'Ketuk kartu untuk melihat pratinjau di atas.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: Color(0xFF059669),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Terbuka • 3/3 syarat terpenuhi',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                    _EquipStatusButton(
                      isUnlocked: true,
                      isEquipped: isBeginnerEquipped,
                      equippedLabel: 'Lepas',
                      equipLabel: 'Pasang',
                      allowUnequipTap: true,
                      onPressed: () async {
                        _clearLockedPreviews();
                        final nextId = isBeginnerEquipped ? null : border.id;
                        await ref
                            .read(profileCustomizationProvider.notifier)
                            .equipBorder(nextId);
                        _showSnack(
                          nextId == null
                              ? 'Border dilepas'
                              : 'Border "${border.name}" dipasang',
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ BANNER

  Widget _buildBannerTab(ProfileCustomizationSnapshot snapshot) {
    final defaultBanner = kProfileBanners.first;
    final exclusiveBanner = kProfileBanners.firstWhere(
      (b) => b.id == kExclusiveBannerId,
    );
    final isExclusiveUnlocked = snapshot.isExclusiveBannerUnlocked;
    final isDefaultEquipped = snapshot.activeBannerId == null;
    final isExclusiveEquipped = snapshot.activeBannerId == exclusiveBanner.id;
    final progress = snapshot.bannerProgress;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        _CosmeticCardShell(
          isSelected: isDefaultEquipped && _lockedPreviewBannerId == null,
          onTap: () async {
            _clearLockedPreviews();
            if (!isDefaultEquipped) {
              await ref
                  .read(profileCustomizationProvider.notifier)
                  .equipBanner(null);
              _showSnack('Banner dikembalikan ke standar');
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 62,
                child: ProfileBannerBackground(
                  bannerId: null,
                  borderRadius: BorderRadius.circular(14),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.eco, color: Color(0xFF6EE7B7), size: 18),
                      SizedBox(width: 6),
                      Text(
                        'Emerald Standar',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          defaultBanner.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          defaultBanner.description,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _EquipStatusButton(
                    isUnlocked: true,
                    isEquipped: isDefaultEquipped,
                    equippedLabel: 'Dipasang',
                    equipLabel: 'Pasang',
                    onPressed: isDefaultEquipped
                        ? null
                        : () async {
                            _clearLockedPreviews();
                            await ref
                                .read(profileCustomizationProvider.notifier)
                                .equipBanner(null);
                            _showSnack('Banner standar dipasang');
                          },
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _CosmeticCardShell(
          isSelected:
              isExclusiveEquipped ||
              _lockedPreviewBannerId == exclusiveBanner.id,
          isLocked: !isExclusiveUnlocked,
          onTap: () {
            if (!isExclusiveUnlocked) {
              setState(() {
                _lockedPreviewBannerId =
                    _lockedPreviewBannerId == exclusiveBanner.id
                        ? null
                        : exclusiveBanner.id;
              });
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  SizedBox(
                    height: 76,
                    child: ProfileBannerBackground(
                      bannerId: exclusiveBanner.id,
                      borderRadius: BorderRadius.circular(14),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xFFFDE68A),
                            size: 20,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Aurora Ekosistem',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isExclusiveUnlocked)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.52),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_rounded,
                              size: 12,
                              color: Colors.white,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Terkunci',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      exclusiveBanner.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _TagPill(
                    label: exclusiveBanner.badgeLabel ?? 'EKSKLUSIF',
                    bgColor: const Color(0xFFFEF3C7),
                    textColor: const Color(0xFFB45309),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                exclusiveBanner.description,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 14),
              if (!isExclusiveUnlocked) ...[
                Text(
                  'Capai salah satu syarat berikut untuk membuka:',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 10),
                _DualProgressBar(
                  icon: Icons.shield_rounded,
                  iconColor: const Color(0xFF059669),
                  label: 'Level ${progress.currentLevel}/${progress.targetLevel}',
                  value: progress.levelRatio,
                  barColor: const Color(0xFF059669),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          'ATAU',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.grey.shade500,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: Colors.grey.shade300)),
                    ],
                  ),
                ),
                _DualProgressBar(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: const Color(0xFFEA580C),
                  label:
                      'Streak ${progress.currentStreak}/${progress.targetStreak} hari',
                  value: progress.streakRatio,
                  barColor: const Color(0xFFEA580C),
                ),
                const SizedBox(height: 10),
                Text(
                  'Ketuk kartu untuk melihat pratinjau di atas.',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade500,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ] else ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: Color(0xFF059669),
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Banner Eksklusif Terbuka',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                    _EquipStatusButton(
                      isUnlocked: true,
                      isEquipped: isExclusiveEquipped,
                      equippedLabel: 'Lepas',
                      equipLabel: 'Pasang',
                      allowUnequipTap: true,
                      onPressed: () async {
                        _clearLockedPreviews();
                        final nextId =
                            isExclusiveEquipped ? null : exclusiveBanner.id;
                        await ref
                            .read(profileCustomizationProvider.notifier)
                            .equipBanner(nextId);
                        _showSnack(
                          nextId == null
                              ? 'Banner eksklusif dilepas'
                              : 'Banner "${exclusiveBanner.name}" dipasang',
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------- TITLE

  Widget _buildTitleTab(ProfileCustomizationSnapshot snapshot) {
    final titles = snapshot.titles;
    final unlockedCount = titles.where((t) => t.isUnlocked).length;
    final equippedId = snapshot.equippedTitle?.id;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        // Ringkasan jumlah gelar + opsi lepas gelar.
        _CosmeticCardShell(
          isSelected: equippedId == null && _lockedPreviewTitle == null,
          onTap: () async {
            _clearLockedPreviews();
            if (equippedId != null) {
              await ref
                  .read(profileCustomizationProvider.notifier)
                  .equipTitle(null);
              _showSnack('Gelar dilepas');
            }
          },
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  color: Color(0xFF059669),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tanpa Gelar',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$unlockedCount dari ${titles.length} gelar terbuka dari koleksi badge',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _EquipStatusButton(
                isUnlocked: true,
                isEquipped: equippedId == null,
                equippedLabel: 'Aktif',
                equipLabel: 'Lepas',
                onPressed: equippedId == null
                    ? null
                    : () async {
                        _clearLockedPreviews();
                        await ref
                            .read(profileCustomizationProvider.notifier)
                            .equipTitle(null);
                        _showSnack('Gelar dilepas');
                      },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ...titles.map((title) {
          final isEquipped = equippedId == title.id;
          final isPreviewing = _lockedPreviewTitle?.id == title.id;
          final progressRatio = title.target > 0
              ? (title.progress / title.target).clamp(0.0, 1.0)
              : 0.0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CosmeticCardShell(
              isSelected: isEquipped || isPreviewing,
              isLocked: !title.isUnlocked,
              onTap: () {
                if (!title.isUnlocked) {
                  setState(() {
                    _lockedPreviewTitle = isPreviewing ? null : title;
                  });
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Opacity(
                            opacity: title.isUnlocked ? 1.0 : 0.65,
                            child: ProfileTitleChip(
                              title: title,
                              onDark: false,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (title.isUnlocked)
                        _EquipStatusButton(
                          isUnlocked: true,
                          isEquipped: isEquipped,
                          equippedLabel: 'Lepas',
                          equipLabel: 'Pasang',
                          allowUnequipTap: true,
                          onPressed: () async {
                            _clearLockedPreviews();
                            final nextId = isEquipped ? null : title.id;
                            await ref
                                .read(profileCustomizationProvider.notifier)
                                .equipTitle(nextId);
                            _showSnack(
                              nextId == null
                                  ? 'Gelar dilepas'
                                  : 'Gelar "${title.name}" dipasang',
                            );
                          },
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                size: 13,
                                color: Colors.grey.shade500,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Terkunci',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  if (!title.isUnlocked) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progressRatio,
                              minHeight: 5,
                              backgroundColor: const Color(0xFFE2E8F0),
                              valueColor: const AlwaysStoppedAnimation(
                                Color(0xFF059669),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${title.progress.clamp(0, title.target)}/${title.target} ${title.unit}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ----------------------------------------------------------------- Subwidgets

class _CosmeticCardShell extends StatelessWidget {
  final Widget child;
  final bool isSelected;
  final bool isLocked;
  final VoidCallback? onTap;

  const _CosmeticCardShell({
    required this.child,
    this.isSelected = false,
    this.isLocked = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isLocked ? const Color(0xFFFAFAFA) : Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF059669)
                  : const Color(0xFFDCEBE4),
              width: isSelected ? 1.8 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _EquipStatusButton extends StatelessWidget {
  final bool isUnlocked;
  final bool isEquipped;
  final String equipLabel;
  final String equippedLabel;
  final bool allowUnequipTap;
  final VoidCallback? onPressed;

  const _EquipStatusButton({
    required this.isUnlocked,
    required this.isEquipped,
    required this.equipLabel,
    required this.equippedLabel,
    this.allowUnequipTap = false,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (isEquipped && !allowUnequipTap) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF6EE7B7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_rounded,
              size: 14,
              color: Color(0xFF059669),
            ),
            const SizedBox(width: 4),
            Text(
              equippedLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF059669),
              ),
            ),
          ],
        ),
      );
    }

    if (isEquipped && allowUnequipTap) {
      return OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF059669),
          side: const BorderSide(color: Color(0xFF059669)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          minimumSize: const Size(0, 34),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          equippedLabel,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
      );
    }

    return ElevatedButton(
      onPressed: isUnlocked ? onPressed : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF059669),
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        minimumSize: const Size(0, 34),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(
        equipLabel,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _RequirementCheckRow extends StatelessWidget {
  final String label;
  final bool isDone;

  const _RequirementCheckRow({required this.label, required this.isDone});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          isDone
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          size: 18,
          color: isDone ? const Color(0xFF059669) : Colors.grey.shade400,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isDone ? FontWeight.w700 : FontWeight.w500,
              color: isDone ? const Color(0xFF065F46) : Colors.grey.shade700,
              decoration: isDone ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DualProgressBar extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final double value;
  final Color barColor;

  const _DualProgressBar({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.barColor,
  });

  @override
  Widget build(BuildContext context) {
    final percent = (value * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const Spacer(),
            Text(
              '$percent%',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: iconColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 7,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: AlwaysStoppedAnimation(barColor),
          ),
        ),
      ],
    );
  }
}

class _TagPill extends StatelessWidget {
  final String label;
  final Color bgColor;
  final Color textColor;

  const _TagPill({
    required this.label,
    required this.bgColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: textColor,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
