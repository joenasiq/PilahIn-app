import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Efek suara pendek untuk popup hadiah (streak, poin, lencana).
enum AppSound {
  /// Streak pemindaian bertambah.
  streakUp,

  /// Poin pemindaian bertambah.
  pointsUp,

  /// Lencana terbuka (mis. streak login 7 hari).
  badgeUnlock,
}

/// Path aset untuk tiap [AppSound], relatif terhadap folder `assets/`.
///
/// Dipisah sebagai fungsi murni supaya bisa diuji tanpa plugin audio.
String assetPathFor(AppSound sound) => switch (sound) {
  AppSound.streakUp => 'audio/streak_up.wav',
  AppSound.pointsUp => 'audio/points_up.wav',
  AppSound.badgeUnlock => 'audio/badge_unlock.wav',
};

/// Konteks audio yang dipakai bersama.
///
/// Android: usage `media` -> memakai STREAM_MUSIC. Dipilih karena stream
/// notifikasi bisa dimatikan (volume 0 / nada dering "Tidak Ada") sehingga
/// efek suara tidak terdengar sama sekali, termasuk di emulator. Konsekuensinya
/// mode senyap Android tidak mematikan efek suara (sama seperti game/video).
/// `audioFocus: none` -> tidak mengambil alih audio focus, musik pengguna tetap
/// berjalan.
///
/// iOS: kategori `ambient` -> bunyi ikut tombol senyap perangkat.
final _soundAudioContext = AudioContext(
  android: const AudioContextAndroid(
    contentType: AndroidContentType.sonification,
    usageType: AndroidUsageType.media,
    audioFocus: AndroidAudioFocus.none,
  ),
  iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
);

/// Pemutar efek suara aplikasi.
///
/// Satu [AudioPlayer] dipakai bersama agar tidak membuka banyak stream native.
/// Semua kegagalan ditelan diam-diam: suara bersifat dekoratif dan tidak boleh
/// menggagalkan alur UI (mis. `MissingPluginException` saat widget test).
class AppSoundService {
  AppSoundService._();

  static AudioPlayer? _player;
  static bool _configured = false;

  /// Putar [sound]. Tidak pernah melempar exception.
  static Future<void> play(AppSound sound) async {
    try {
      final player = _player ??= AudioPlayer();
      if (!_configured) {
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setAudioContext(_soundAudioContext);
        _configured = true;
      }
      await player.play(AssetSource(assetPathFor(sound)));
    } catch (e) {
      // Suara bersifat dekoratif: jangan gagalkan alur UI, tapi tetap
      // tinggalkan jejak agar mudah didiagnosis.
      debugPrint('AppSoundService gagal memutar $sound: $e');
    }
  }

  /// Lepas resource native (dipakai bila perlu reset, mis. saat logout).
  static Future<void> dispose() async {
    final player = _player;
    _player = null;
    _configured = false;
    try {
      await player?.dispose();
    } catch (_) {
      // Abaikan kegagalan pelepasan resource.
    }
  }
}
