import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilahin_app/core/audio/app_sound_service.dart';

void main() {
  group('assetPathFor', () {
    test('setiap efek suara menunjuk ke file .wav yang berbeda', () {
      final paths = AppSound.values.map(assetPathFor).toList();

      expect(paths.toSet().length, AppSound.values.length);
      for (final path in paths) {
        expect(path, endsWith('.wav'));
        expect(path, startsWith('audio/'));
      }
    });

    test('path cocok dengan nama file yang diharapkan', () {
      expect(assetPathFor(AppSound.streakUp), 'audio/streak_up.wav');
      expect(assetPathFor(AppSound.pointsUp), 'audio/points_up.wav');
      expect(assetPathFor(AppSound.badgeUnlock), 'audio/badge_unlock.wav');
    });
  });

  group('berkas aset', () {
    test('semua berkas suara benar-benar ada di assets/audio', () {
      for (final sound in AppSound.values) {
        final file = File('assets/${assetPathFor(sound)}');
        expect(
          file.existsSync(),
          isTrue,
          reason: 'Berkas ${file.path} tidak ditemukan. Pastikan aset '
              'audio sudah dibuat dan didaftarkan di pubspec.yaml.',
        );
        expect(file.lengthSync(), greaterThan(1000));
      }
    });

    test('berkas suara berformat WAV PCM yang valid', () {
      for (final sound in AppSound.values) {
        final bytes = File('assets/${assetPathFor(sound)}').readAsBytesSync();

        expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
        // audioFormat 1 = PCM, channel 1 = mono
        expect(bytes[20] | (bytes[21] << 8), 1);
        expect(bytes[22] | (bytes[23] << 8), 1);
      }
    });
  });
}
