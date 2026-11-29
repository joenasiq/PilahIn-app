import '../../gamification/domain/badge.dart';
import '../../gamification/domain/reference_data.dart';

/// ID border gratis pemula (terbuka setelah 3 syarat awal terpenuhi).
const String kBeginnerBorderId = 'beginner_emerald';

/// ID banner eksklusif (terbuka saat Level 50 ATAU Streak 60 hari).
const String kExclusiveBannerId = 'exclusive_aurora';

/// Ambang syarat Banner Eksklusif.
const int kBannerRequiredLevel = 50;
const int kBannerRequiredStreak = 60;

/// Jenis item kosmetik profil.
enum CosmeticCategory { border, banner, title }

/// Definisi Border (bingkai avatar).
class ProfileBorderItem {
  final String id;
  final String name;
  final String description;
  final String badgeLabel;

  const ProfileBorderItem({
    required this.id,
    required this.name,
    required this.description,
    required this.badgeLabel,
  });
}

/// Definisi Banner (latar header profil).
class ProfileBannerItem {
  final String id;
  final String name;
  final String description;
  final bool isDefault;
  final String? badgeLabel;

  const ProfileBannerItem({
    required this.id,
    required this.name,
    required this.description,
    this.isDefault = false,
    this.badgeLabel,
  });
}

/// Definisi Title (gelar yang diturunkan langsung dari badge/achievement).
class ProfileTitleItem {
  final String id;
  final String name;
  final String description;
  final String iconKey;
  final String category;
  final int progress;
  final int target;
  final String unit;
  final bool isUnlocked;

  const ProfileTitleItem({
    required this.id,
    required this.name,
    required this.description,
    required this.iconKey,
    required this.category,
    required this.progress,
    required this.target,
    required this.unit,
    required this.isUnlocked,
  });

  factory ProfileTitleItem.fromBadge(AppBadge badge) {
    return ProfileTitleItem(
      id: badge.id,
      name: badge.nama,
      description: badge.deskripsi,
      iconKey: badge.iconKey,
      category: badge.kategori,
      progress: badge.progres,
      target: badge.target,
      unit: badge.satuan,
      isUnlocked: badge.isOpen,
    );
  }
}

/// Katalog statis Border (1 border gratis khusus pemula).
const List<ProfileBorderItem> kProfileBorders = [
  ProfileBorderItem(
    id: kBeginnerBorderId,
    name: 'Tunas Pemula',
    description: 'Bingkai emerald beraksen emas khusus pemilah pemula.',
    badgeLabel: 'GRATIS PEMULA',
  ),
];

/// Katalog statis Banner (default standar + 1 banner eksklusif).
const List<ProfileBannerItem> kProfileBanners = [
  ProfileBannerItem(
    id: 'default',
    name: 'Emerald Standar',
    description: 'Tampilan latar profil standar PilahIn.',
    isDefault: true,
  ),
  ProfileBannerItem(
    id: kExclusiveBannerId,
    name: 'Aurora Ekosistem',
    description: 'Banner eksklusif bagi pejuang lingkungan berdedikasi tinggi.',
    badgeLabel: 'EKSKLUSIF',
  ),
];

/// Progres 3 syarat untuk membuka Border Pemula (0/3 .. 3/3).
class BorderUnlockProgress {
  final bool hasLoggedIn;
  final bool hasFirstScan;
  final bool hasCompletedDailyQuest;

  const BorderUnlockProgress({
    required this.hasLoggedIn,
    required this.hasFirstScan,
    required this.hasCompletedDailyQuest,
  });

  static const BorderUnlockProgress empty = BorderUnlockProgress(
    hasLoggedIn: false,
    hasFirstScan: false,
    hasCompletedDailyQuest: false,
  );

  static const int totalRequirements = 3;

  int get completedCount =>
      (hasLoggedIn ? 1 : 0) +
      (hasFirstScan ? 1 : 0) +
      (hasCompletedDailyQuest ? 1 : 0);

  double get ratio => completedCount / totalRequirements;

  bool get isComplete =>
      hasLoggedIn && hasFirstScan && hasCompletedDailyQuest;
}

/// Progres 2 syarat alternatif untuk membuka Banner Eksklusif
/// (Level 50 ATAU Streak 60 hari).
class BannerUnlockProgress {
  final int currentLevel;
  final int targetLevel;
  final int currentStreak;
  final int targetStreak;

  const BannerUnlockProgress({
    required this.currentLevel,
    this.targetLevel = kBannerRequiredLevel,
    required this.currentStreak,
    this.targetStreak = kBannerRequiredStreak,
  });

  static const BannerUnlockProgress empty = BannerUnlockProgress(
    currentLevel: 1,
    currentStreak: 0,
  );

  double get levelRatio =>
      targetLevel > 0 ? (currentLevel / targetLevel).clamp(0.0, 1.0) : 0.0;

  double get streakRatio =>
      targetStreak > 0 ? (currentStreak / targetStreak).clamp(0.0, 1.0) : 0.0;

  bool get isLevelMet => currentLevel >= targetLevel;
  bool get isStreakMet => currentStreak >= targetStreak;
  bool get isComplete => isLevelMet || isStreakMet;
}

/// Event notifikasi singkat ketika item kustomisasi baru terbuka.
class CosmeticUnlockEvent {
  final CosmeticCategory category;
  final String itemId;
  final String itemName;

  const CosmeticUnlockEvent({
    required this.category,
    required this.itemId,
    required this.itemName,
  });

  String get notificationKey => '${category.name}:$itemId';

  String get message {
    switch (category) {
      case CosmeticCategory.border:
        return 'Border "$itemName" berhasil terbuka!';
      case CosmeticCategory.banner:
        return 'Banner Eksklusif "$itemName" berhasil terbuka!';
      case CosmeticCategory.title:
        return 'Gelar "$itemName" berhasil terbuka!';
    }
  }
}

/// Data kustomisasi profil yang disimpan persisten (Firestore / SharedPreferences).
class ProfileCustomizationState {
  /// ID border yang terpasang (`null` = standar tanpa bingkai khusus).
  final String? equippedBorderId;

  /// ID banner yang terpasang (`null` = banner standar).
  final String? equippedBannerId;

  /// ID badge untuk Title yang terpasang (`null` = tanpa gelar).
  final String? equippedTitleId;

  /// Border yang sudah terbuka permanen.
  final Set<String> unlockedBorderIds;

  /// Banner yang sudah terbuka permanen.
  final Set<String> unlockedBannerIds;

  /// Flag permanen apakah pengguna pernah menyelesaikan daily quest pertama.
  final bool hasCompletedDailyQuest;

  /// Kunci item yang sudah pernah memunculkan notifikasi unlock
  /// (`border:<id>`, `banner:<id>`, `title:<id>`).
  final Set<String> notifiedUnlockIds;

  /// Menandai apakah daftar `notifiedUnlockIds` sudah pernah diinisialisasi
  /// (supaya user lama dengan banyak badge terbuka tidak dibanjiri toast).
  final bool initializedNotifications;

  const ProfileCustomizationState({
    this.equippedBorderId,
    this.equippedBannerId,
    this.equippedTitleId,
    this.unlockedBorderIds = const {},
    this.unlockedBannerIds = const {},
    this.hasCompletedDailyQuest = false,
    this.notifiedUnlockIds = const {},
    this.initializedNotifications = false,
  });

  static const ProfileCustomizationState empty = ProfileCustomizationState();

  bool isBorderUnlocked(String borderId) =>
      unlockedBorderIds.contains(borderId);

  bool isBannerUnlocked(String bannerId) =>
      bannerId == 'default' || unlockedBannerIds.contains(bannerId);

  ProfileCustomizationState copyWith({
    String? equippedBorderId,
    bool clearEquippedBorder = false,
    String? equippedBannerId,
    bool clearEquippedBanner = false,
    String? equippedTitleId,
    bool clearEquippedTitle = false,
    Set<String>? unlockedBorderIds,
    Set<String>? unlockedBannerIds,
    bool? hasCompletedDailyQuest,
    Set<String>? notifiedUnlockIds,
    bool? initializedNotifications,
  }) {
    return ProfileCustomizationState(
      equippedBorderId: clearEquippedBorder
          ? null
          : (equippedBorderId ?? this.equippedBorderId),
      equippedBannerId: clearEquippedBanner
          ? null
          : (equippedBannerId ?? this.equippedBannerId),
      equippedTitleId: clearEquippedTitle
          ? null
          : (equippedTitleId ?? this.equippedTitleId),
      unlockedBorderIds: unlockedBorderIds ?? this.unlockedBorderIds,
      unlockedBannerIds: unlockedBannerIds ?? this.unlockedBannerIds,
      hasCompletedDailyQuest:
          hasCompletedDailyQuest ?? this.hasCompletedDailyQuest,
      notifiedUnlockIds: notifiedUnlockIds ?? this.notifiedUnlockIds,
      initializedNotifications:
          initializedNotifications ?? this.initializedNotifications,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'equipped_border_id': equippedBorderId,
      'equipped_banner_id': equippedBannerId,
      'equipped_title_id': equippedTitleId,
      'unlocked_borders': unlockedBorderIds.toList(),
      'unlocked_banners': unlockedBannerIds.toList(),
      'has_completed_daily_quest': hasCompletedDailyQuest,
      'notified_unlocks': notifiedUnlockIds.toList(),
      'initialized_notifications': initializedNotifications,
    };
  }

  factory ProfileCustomizationState.fromMap(Map<String, dynamic>? map) {
    if (map == null) return ProfileCustomizationState.empty;

    Set<String> readSet(String key) {
      final raw = map[key];
      if (raw is Iterable) {
        return raw.whereType<String>().toSet();
      }
      return const {};
    }

    String? readNonEmpty(String key) {
      final raw = map[key];
      if (raw is String && raw.trim().isNotEmpty) return raw.trim();
      return null;
    }

    return ProfileCustomizationState(
      equippedBorderId: readNonEmpty('equipped_border_id'),
      equippedBannerId: readNonEmpty('equipped_banner_id'),
      equippedTitleId: readNonEmpty('equipped_title_id'),
      unlockedBorderIds: readSet('unlocked_borders'),
      unlockedBannerIds: readSet('unlocked_banners'),
      hasCompletedDailyQuest: map['has_completed_daily_quest'] == true,
      notifiedUnlockIds: readSet('notified_unlocks'),
      initializedNotifications: map['initialized_notifications'] == true,
    );
  }
}

/// Snapshot lengkap untuk kebutuhan UI Profil & Halaman Kustomisasi.
class ProfileCustomizationSnapshot {
  final ProfileCustomizationState state;
  final BorderUnlockProgress borderProgress;
  final BannerUnlockProgress bannerProgress;
  final List<ProfileTitleItem> titles;
  final List<CosmeticUnlockEvent> pendingToasts;

  const ProfileCustomizationSnapshot({
    required this.state,
    required this.borderProgress,
    required this.bannerProgress,
    required this.titles,
    this.pendingToasts = const [],
  });

  static ProfileCustomizationSnapshot empty() => ProfileCustomizationSnapshot(
    state: ProfileCustomizationState.empty,
    borderProgress: BorderUnlockProgress.empty,
    bannerProgress: BannerUnlockProgress.empty,
    titles: kBadges
        .map(
          (def) => ProfileTitleItem(
            id: def.code,
            name: def.name,
            description: def.description,
            iconKey: def.iconKey,
            category: def.category,
            progress: 0,
            target: def.target,
            unit: def.unit,
            isUnlocked: false,
          ),
        )
        .toList(),
  );

  bool get isBeginnerBorderUnlocked =>
      state.isBorderUnlocked(kBeginnerBorderId) || borderProgress.isComplete;

  bool get isExclusiveBannerUnlocked =>
      state.isBannerUnlocked(kExclusiveBannerId) || bannerProgress.isComplete;

  /// Title aktif yang sedang dipasang (null jika belum pasang / belum terbuka).
  ProfileTitleItem? get equippedTitle {
    final id = state.equippedTitleId;
    if (id == null) return null;
    for (final title in titles) {
      if (title.id == id && title.isUnlocked) return title;
    }
    return null;
  }

  /// Border aktif yang valid (terbuka).
  String? get activeBorderId {
    final id = state.equippedBorderId;
    if (id == null) return null;
    if (id == kBeginnerBorderId && isBeginnerBorderUnlocked) return id;
    return null;
  }

  /// Banner aktif yang valid (terbuka).
  String? get activeBannerId {
    final id = state.equippedBannerId;
    if (id == null || id == 'default') return null;
    if (id == kExclusiveBannerId && isExclusiveBannerUnlocked) return id;
    return null;
  }

  ProfileCustomizationSnapshot copyWith({
    ProfileCustomizationState? state,
    BorderUnlockProgress? borderProgress,
    BannerUnlockProgress? bannerProgress,
    List<ProfileTitleItem>? titles,
    List<CosmeticUnlockEvent>? pendingToasts,
  }) {
    return ProfileCustomizationSnapshot(
      state: state ?? this.state,
      borderProgress: borderProgress ?? this.borderProgress,
      bannerProgress: bannerProgress ?? this.bannerProgress,
      titles: titles ?? this.titles,
      pendingToasts: pendingToasts ?? this.pendingToasts,
    );
  }
}

/// Hasil evaluasi murni auto-unlock kosmetik (deterministik, mudah diuji unit).
class CustomizationEvaluationResult {
  final ProfileCustomizationState updatedState;
  final BorderUnlockProgress borderProgress;
  final BannerUnlockProgress bannerProgress;
  final List<ProfileTitleItem> titles;
  final List<CosmeticUnlockEvent> newUnlocks;
  final bool stateChanged;

  const CustomizationEvaluationResult({
    required this.updatedState,
    required this.borderProgress,
    required this.bannerProgress,
    required this.titles,
    required this.newUnlocks,
    required this.stateChanged,
  });
}

/// Mengevaluasi progres & auto-unlock Border, Banner, dan Title secara murni.
///
/// - Border Pemula: terbuka permanen saat [isLoggedIn], [totalScans] >= 1,
///   dan ([stored.hasCompletedDailyQuest] || [completedDailyQuestNow]).
/// - Banner Eksklusif: terbuka permanen saat [currentLevel] >= 50 ATAU
///   [bestStreakDays] >= 60.
/// - Title: diturunkan langsung dari [badges] (terbuka segera saat `isOpen`).
CustomizationEvaluationResult evaluateCustomizationUnlocks({
  required ProfileCustomizationState stored,
  required bool isLoggedIn,
  required int totalScans,
  required bool completedDailyQuestNow,
  required int currentLevel,
  required int bestStreakDays,
  required List<AppBadge> badges,
}) {
  final dailyQuestDone =
      stored.hasCompletedDailyQuest || completedDailyQuestNow;
  final borderAlreadyUnlocked = stored.isBorderUnlocked(kBeginnerBorderId);

  // Jika border sudah terbuka permanen, ketiga syarat dianggap terpenuhi.
  final borderProgress = BorderUnlockProgress(
    hasLoggedIn: borderAlreadyUnlocked || isLoggedIn,
    hasFirstScan: borderAlreadyUnlocked || totalScans >= 1,
    hasCompletedDailyQuest: borderAlreadyUnlocked || dailyQuestDone,
  );

  final bannerProgress = BannerUnlockProgress(
    currentLevel: currentLevel,
    currentStreak: bestStreakDays,
  );

  final unlockedBorders = Set<String>.from(stored.unlockedBorderIds);
  final unlockedBanners = Set<String>.from(stored.unlockedBannerIds);
  final notified = Set<String>.from(stored.notifiedUnlockIds);
  final newUnlocks = <CosmeticUnlockEvent>[];

  // 1. Auto-unlock Border Pemula.
  if (borderProgress.isComplete && !unlockedBorders.contains(kBeginnerBorderId)) {
    unlockedBorders.add(kBeginnerBorderId);
  }
  if (unlockedBorders.contains(kBeginnerBorderId)) {
    final event = CosmeticUnlockEvent(
      category: CosmeticCategory.border,
      itemId: kBeginnerBorderId,
      itemName: kProfileBorders.first.name,
    );
    if (!notified.contains(event.notificationKey)) {
      notified.add(event.notificationKey);
      newUnlocks.add(event);
    }
  }

  // 2. Auto-unlock Banner Eksklusif.
  if (bannerProgress.isComplete &&
      !unlockedBanners.contains(kExclusiveBannerId)) {
    unlockedBanners.add(kExclusiveBannerId);
  }
  if (unlockedBanners.contains(kExclusiveBannerId)) {
    final event = CosmeticUnlockEvent(
      category: CosmeticCategory.banner,
      itemId: kExclusiveBannerId,
      itemName: kProfileBanners
          .firstWhere((b) => b.id == kExclusiveBannerId)
          .name,
    );
    if (!notified.contains(event.notificationKey)) {
      notified.add(event.notificationKey);
      newUnlocks.add(event);
    }
  }

  // 3. Title langsung dari badge yang terbuka (urut: terbuka dulu, lalu terkunci).
  final titles = badges.map(ProfileTitleItem.fromBadge).toList();
  final unlockedTitles = titles.where((t) => t.isUnlocked).toList();
  if (!stored.initializedNotifications) {
    // Saat inisialisasi pertama: catat title dari badge lama agar user lama
    // tidak dibanjiri banyak toast sekaligus, kecuali tepat 1 badge baru.
    if (unlockedTitles.length == 1) {
      final t = unlockedTitles.first;
      final event = CosmeticUnlockEvent(
        category: CosmeticCategory.title,
        itemId: t.id,
        itemName: t.name,
      );
      if (!notified.contains(event.notificationKey)) {
        notified.add(event.notificationKey);
        newUnlocks.add(event);
      }
    } else {
      for (final t in unlockedTitles) {
        notified.add('${CosmeticCategory.title.name}:${t.id}');
      }
    }
  } else {
    for (final t in unlockedTitles) {
      final event = CosmeticUnlockEvent(
        category: CosmeticCategory.title,
        itemId: t.id,
        itemName: t.name,
      );
      if (!notified.contains(event.notificationKey)) {
        notified.add(event.notificationKey);
        newUnlocks.add(event);
      }
    }
  }

  // Urutkan title: terbuka dulu, mempertahankan urutan katalog asli.
  titles.sort((a, b) {
    if (a.isUnlocked == b.isUnlocked) return 0;
    return a.isUnlocked ? -1 : 1;
  });

  final updatedState = stored.copyWith(
    unlockedBorderIds: unlockedBorders,
    unlockedBannerIds: unlockedBanners,
    hasCompletedDailyQuest: dailyQuestDone,
    notifiedUnlockIds: notified,
    initializedNotifications: true,
  );

  final stateChanged =
      updatedState.hasCompletedDailyQuest != stored.hasCompletedDailyQuest ||
      updatedState.initializedNotifications !=
          stored.initializedNotifications ||
      updatedState.unlockedBorderIds.length !=
          stored.unlockedBorderIds.length ||
      updatedState.unlockedBannerIds.length !=
          stored.unlockedBannerIds.length ||
      updatedState.notifiedUnlockIds.length != stored.notifiedUnlockIds.length;

  return CustomizationEvaluationResult(
    updatedState: updatedState,
    borderProgress: borderProgress,
    bannerProgress: bannerProgress,
    titles: titles,
    newUnlocks: newUnlocks,
    stateChanged: stateChanged,
  );
}
