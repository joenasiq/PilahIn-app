import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../gamification/presentation/badge_colors.dart';
import '../../../gamification/presentation/badge_icons.dart';
import '../../domain/profile_customization.dart';

/// Latar Banner untuk header Profil dan Live Preview.
///
/// - `null` / `'default'`: Emerald standar PilahIn (selaras header eksisting).
/// - [kExclusiveBannerId]: Banner Eksklusif *"Aurora Ekosistem"* dengan gradien
///   emerald-teal-indigo, sorotan aurora emas, dan ornamen daun/bintang.
class ProfileBannerBackground extends StatelessWidget {
  final String? bannerId;
  final Widget child;
  final BorderRadiusGeometry borderRadius;

  const ProfileBannerBackground({
    super.key,
    required this.bannerId,
    required this.child,
    this.borderRadius = const BorderRadius.only(
      bottomLeft: Radius.circular(32),
      bottomRight: Radius.circular(32),
    ),
  });

  bool get isExclusive => bannerId == kExclusiveBannerId;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: isExclusive
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF042F2E),
                  Color(0xFF065F46),
                  Color(0xFF0F766E),
                  Color(0xFF1E3A5F),
                ],
                stops: [0.0, 0.38, 0.72, 1.0],
              )
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF064E3B), Color(0xFF022C22)],
              ),
        borderRadius: borderRadius,
        border: isExclusive
            ? Border.all(
                color: const Color(0xFFFBBF24).withValues(alpha: 0.45),
                width: 1.2,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: isExclusive
                ? const Color(0xFF0F766E).withValues(alpha: 0.45)
                : const Color(0xFF064E3B),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (isExclusive) ...[
            // Sorotan aurora emerald & emas di sudut.
            Positioned(
              right: -40,
              top: -35,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFBBF24).withValues(alpha: 0.24),
                      const Color(0xFF34D399).withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: -45,
              bottom: -45,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF38BDF8).withValues(alpha: 0.22),
                      const Color(0xFF10B981).withValues(alpha: 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 22,
              top: 18,
              child: Icon(
                Icons.auto_awesome_rounded,
                size: 22,
                color: const Color(0xFFFDE68A).withValues(alpha: 0.35),
              ),
            ),
            Positioned(
              left: 22,
              bottom: 18,
              child: Icon(
                Icons.eco_rounded,
                size: 26,
                color: const Color(0xFF6EE7B7).withValues(alpha: 0.22),
              ),
            ),
            // Garis aksen emas halus di bawah banner.
            Positioned(
              left: 36,
              right: 36,
              bottom: 0,
              child: Container(
                height: 2.5,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Color(0xFFFBBF24),
                      Color(0xFF34D399),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ] else ...[
            Positioned(
              right: -25,
              top: -15,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              left: -30,
              bottom: -20,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.04),
                ),
              ),
            ),
          ],
          child,
        ],
      ),
    );
  }
}

/// Bingkai Avatar (Border) untuk Profil dan Live Preview.
///
/// - `null`: ring standar PilahIn (selaras eksisting).
/// - [kBeginnerBorderId]: *"Tunas Pemula"* — bingkai dua lapis emerald-emas
///   berkilau lengkap dengan ornamen tunas daun emas di puncak bingkai.
class ProfileAvatarFrame extends StatelessWidget {
  final String? borderId;
  final Widget child;
  final double crestSize;

  const ProfileAvatarFrame({
    super.key,
    required this.borderId,
    required this.child,
    this.crestSize = 20,
  });

  bool get isBeginnerBorder => borderId == kBeginnerBorderId;

  @override
  Widget build(BuildContext context) {
    if (!isBeginnerBorder) {
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [Color(0xFFFBBF24), Color(0xFF34D399)],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: child,
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          key: const ValueKey('profile-beginner-border-frame'),
          padding: const EdgeInsets.all(4.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const SweepGradient(
              colors: [
                Color(0xFF10B981),
                Color(0xFFFBBF24),
                Color(0xFF34D399),
                Color(0xFFF59E0B),
                Color(0xFF059669),
                Color(0xFF10B981),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF34D399).withValues(alpha: 0.48),
                blurRadius: 14,
                spreadRadius: 1.5,
              ),
              BoxShadow(
                color: const Color(0xFFFBBF24).withValues(alpha: 0.30),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF064E3B),
            ),
            child: child,
          ),
        ),
        // Ornamen tunas emas di bagian atas bingkai.
        Positioned(
          top: -(crestSize * 0.42),
          child: Container(
            width: crestSize,
            height: crestSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFDE68A), Color(0xFFF59E0B)],
              ),
              border: Border.all(color: Colors.white, width: 1.6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              Icons.eco_rounded,
              size: crestSize * 0.62,
              color: const Color(0xFF064E3B),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pill gelar (Title) dari badge/achievement yang dipasang di profil
/// (dan siap dipakai ulang di Leaderboard jika fitur tersebut ditambahkan).
class ProfileTitleChip extends StatelessWidget {
  final ProfileTitleItem title;
  final bool onDark;
  final bool compact;

  const ProfileTitleChip({
    super.key,
    required this.title,
    this.onDark = true,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = badgeColorFor(title.id);
    final icon = badgeIconFor(title.iconKey);

    return Container(
      key: ValueKey('profile-title-chip-${title.id}'),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: onDark
              ? [
                  colors.start.withValues(alpha: 0.30),
                  colors.end.withValues(alpha: 0.45),
                ]
              : [
                  colors.start.withValues(alpha: 0.16),
                  colors.end.withValues(alpha: 0.24),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: onDark
              ? colors.start.withValues(alpha: 0.72)
              : colors.end.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: compact ? 13 : 14,
            color: onDark ? const Color(0xFFFDE68A) : colors.end,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              title.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: onDark ? Colors.white : colors.end,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 11 : 12,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu Live Preview di bagian atas halaman Kustomisasi Profil.
class ProfileLivePreviewCard extends StatelessWidget {
  final String displayName;
  final bool isGuest;
  final int level;
  final String levelName;
  final Uint8List? avatarBytes;
  final String? networkPhotoUrl;
  final String? previewBorderId;
  final String? previewBannerId;
  final ProfileTitleItem? previewTitle;
  final bool isPreviewingLocked;

  const ProfileLivePreviewCard({
    super.key,
    required this.displayName,
    required this.isGuest,
    required this.level,
    required this.levelName,
    this.avatarBytes,
    this.networkPhotoUrl,
    required this.previewBorderId,
    required this.previewBannerId,
    required this.previewTitle,
    this.isPreviewingLocked = false,
  });

  @override
  Widget build(BuildContext context) {
    final initial =
        displayName.trim().isNotEmpty ? displayName.trim()[0].toUpperCase() : '?';

    return ProfileBannerBackground(
      bannerId: previewBannerId,
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProfileAvatarFrame(
                    borderId: previewBorderId,
                    crestSize: 18,
                    child: CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.white,
                      child: ClipOval(
                        child: SizedBox(
                          width: 64,
                          height: 64,
                          child: _buildAvatarContent(initial),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (previewTitle != null) ...[
                    const SizedBox(height: 6),
                    ProfileTitleChip(
                      title: previewTitle!,
                      onDark: true,
                      compact: true,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.28),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.shield_rounded,
                          size: 13,
                          color: Color(0xFFFBBF24),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Level $level: $levelName',
                          style: const TextStyle(
                            color: Color(0xFFECFDF5),
                            fontWeight: FontWeight.w700,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Label "Pratinjau Langsung" / "Pratinjau • Terkunci" di pojok kanan atas.
          Positioned(
            top: 10,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: isPreviewingLocked
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.92)
                    : Colors.black.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isPreviewingLocked
                        ? Icons.lock_rounded
                        : Icons.visibility_rounded,
                    size: 11,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isPreviewingLocked ? 'Pratinjau • Terkunci' : 'Live Preview',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarContent(String initial) {
    if (!isGuest && avatarBytes != null && avatarBytes!.isNotEmpty) {
      return Image.memory(
        avatarBytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(initial),
      );
    }
    if (!isGuest &&
        networkPhotoUrl != null &&
        networkPhotoUrl!.startsWith('http')) {
      return Image.network(
        networkPhotoUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(initial),
      );
    }
    return _placeholder(initial);
  }

  Widget _placeholder(String initial) {
    if (isGuest) {
      return const Icon(Icons.person, size: 32, color: Color(0xFF059669));
    }
    return Center(
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: Color(0xFF065F46),
        ),
      ),
    );
  }
}
