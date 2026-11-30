import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:pilahin_app/features/scan/data/yolo_waste_classifier.dart';

void main() {
  List<List<double>> blank(int anchors, int numClasses) => List.generate(
    4 + numClasses,
    (_) => List<double>.filled(anchors, 0),
  );

  // Koordinat dalam piksel kanvas 640 (letterbox penuh, tanpa padding).
  void set(
    List<List<double>> o,
    int a,
    double xc,
    double yc,
    double w,
    double h,
    Map<int, double> scores,
  ) {
    o[0][a] = xc;
    o[1][a] = yc;
    o[2][a] = w;
    o[3][a] = h;
    scores.forEach((c, s) => o[4 + c][a] = s);
  }

  group('calibrate (V4)', () {
    test('skor < 0.22 tetap apa adanya (tidak yakin)', () {
      expect(YoloWasteClassifier.calibrate(0.049), closeTo(0.049, 1e-9));
      expect(YoloWasteClassifier.calibrate(0.19), lessThan(0.20));
      expect(YoloWasteClassifier.calibrate(0.21), lessThan(0.60));
    });

    test('skor >= 0.22 dipetakan halus & proporsional ke 0.62..0.96', () {
      expect(YoloWasteClassifier.calibrate(0.22), closeTo(0.62, 1e-9));
      expect(
        YoloWasteClassifier.calibrate(0.50),
        greaterThan(YoloWasteClassifier.calibrate(0.30)),
      );
      expect(YoloWasteClassifier.calibrate(0.95), closeTo(0.96, 1e-9));
    });
  });

  group('extractCandidates (V4 Multi-Object)', () {
    test('un-letterbox 3:4 portrait (480x640, padX=80) ke koordinat gambar asli', () {
      const labels = ['paper', 'plastic'];
      final o = blank(1, 2);
      set(o, 0, 320, 320, 240, 320, {0: 0.8});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 1,
        padX: 80,
        newWidth: 480,
        newHeight: 640,
      );
      final b = r.primary.single.box;
      expect(b.left, closeTo(0.25, 1e-9));
      expect(b.right, closeTo(0.75, 1e-9));
      expect(b.top, closeTo(0.25, 1e-9));
      expect(b.bottom, closeTo(0.75, 1e-9));
    });

    test('tie-breaker ringan: paper menang atas cardboard bila paper >= 0.45 * cardboard', () {
      const labels = ['cardboard', 'paper'];
      final o = blank(2, 2);
      set(o, 0, 200, 320, 200, 200, {0: 0.60, 1: 0.28});
      set(o, 1, 450, 320, 200, 200, {0: 0.60, 1: 0.20});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 2,
      );
      expect(r.primary.length, 2);
      expect(r.primary.any((d) => d.classIndex == 1), isTrue);
      expect(r.primary.any((d) => d.classIndex == 0), isTrue);
    });

    test('clothes faktor ringan 0.90 tidak memotong skor secara ekstrem', () {
      const labels = ['clothes', 'plastic'];
      final o = blank(1, 2);
      set(o, 0, 320, 320, 200, 200, {0: 0.50, 1: 0.10});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 1,
      );
      expect(r.primary.single.classIndex, 0);
      expect(r.primary.single.rawScore, closeTo(0.45, 1e-9));
    });

    test('Guarded Transparency Assist mengangkat kelas transparan dominan (0.05..0.20, area 0.04..0.65)', () {
      const labels = ['plastic', 'paper', 'cardboard'];
      final o = blank(1, 3);
      set(o, 0, 320, 320, 200, 384, {0: 0.08, 1: 0.015, 2: 0.01});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 1,
      );
      final d = r.primary.single;
      expect(d.classIndex, 0);
      expect(d.rawScore, closeTo(0.08, 1e-9));
      expect(d.effectiveScore, inInclusiveRange(0.24, 0.58));
    });

    test('objek kecil (width >= 0.025, height >= 0.025, area >= 0.0012) tidak terbuang', () {
      const labels = ['battery'];
      final o = blank(2, 1);
      // 0: 24x24 pada 640 -> w=0.0375, h=0.0375, area=0.0014 >= 0.0012 (lolos)
      set(o, 0, 200, 200, 24, 24, {0: 0.70});
      // 1: 10x10 pada 640 -> w=0.0156 < 0.025 (dibuang)
      set(o, 1, 400, 400, 10, 10, {0: 0.90});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 2,
      );
      expect(r.primary.length, 1);
      expect(r.primary.single.box.width, closeTo(24 / 640, 1e-9));
    });

    test('kotak raksasa (> 0.80 luas) dipenalti 0.55', () {
      const labels = ['paper'];
      final o = blank(1, 1);
      set(o, 0, 320, 320, 600, 600, {0: 0.60});
      final r = YoloWasteClassifier.extractCandidates(
        o,
        labels: labels,
        numAnchors: 1,
      );
      expect(r.primary.single.score, closeTo(0.33, 1e-9));
    });
  });

  group('mergeSameClass & Box-Relative Class-Agnostic NMS', () {
    YoloDetection det(Rect box, double s, int c) =>
        YoloDetection(box, s, c, rawScore: s, effectiveScore: s);

    test('fragmen 1 objek sekelas dengan IoU > 0.30 digabung menjadi 1 kotak', () {
      final r = YoloWasteClassifier.mergeSameClass([
        det(const Rect.fromLTRB(0.30, 0.20, 0.55, 0.55), 0.70, 0),
        det(const Rect.fromLTRB(0.32, 0.30, 0.57, 0.65), 0.55, 0),
      ]);
      expect(r.length, 1);
      expect(r.single.box.top, closeTo(0.20, 1e-9));
      expect(r.single.box.bottom, closeTo(0.65, 1e-9));
    });

    test('2 objek sekelas yang berdekatan (IoU ~ 0.15) TIDAK melebur jadi 1', () {
      final r = YoloWasteClassifier.mergeSameClass([
        det(const Rect.fromLTRB(0.10, 0.30, 0.36, 0.70), 0.80, 0),
        det(const Rect.fromLTRB(0.30, 0.30, 0.56, 0.70), 0.72, 0),
      ]);
      expect(r.length, 2);
    });

    test('Kardus di dalam kotak Kertas (containment > 0.72) disuppress oleh agnostic NMS', () {
      final r = YoloWasteClassifier.nms([
        det(const Rect.fromLTRB(0.10, 0.30, 0.45, 0.70), 0.90, 1),
        det(const Rect.fromLTRB(0.15, 0.35, 0.40, 0.65), 0.70, 0),
      ]);
      expect(r.length, 1);
      expect(r.single.classIndex, 1);
    });
  });

  group('Multi-Object 3+ Objek & Keamanan Negative Background', () {
    test('1) 3 objek berbeda kelas dalam 1 frame yang berdekatan (centerDistance ~ 0.13) -> ketiganya lolos NMS', () {
      const labels = ['paper', 'plastic', 'metal'];
      final o = blank(3, 3);
      // 3 objek berjejer rapat di tengah (width=0.11, height=0.14 -> diag ~ 0.178;
      // 0.32 * diag = 0.057 < centerDistance 0.13).
      set(o, 0, 236, 320, 70, 90, {0: 0.82}); // cx=0.369
      set(o, 1, 320, 320, 70, 90, {1: 0.68}); // cx=0.500 (dist ~ 0.131)
      set(o, 2, 404, 320, 70, 90, {2: 0.54}); // cx=0.631 (dist ~ 0.131)

      final r = YoloWasteClassifier.postprocess(
        o,
        labels: labels,
        numAnchors: 3,
      );
      expect(r.length, 3);
      expect(r.map((d) => d.classIndex).toSet(), {0, 1, 2});
      for (final d in r) {
        expect(d.score, greaterThanOrEqualTo(0.62));
      }
    });

    test('2) 3 objek dengan 2 kelas sama + 1 kelas berbeda yang berdekatan -> ketiganya tetap terpisah', () {
      const labels = ['plastic', 'paper'];
      final o = blank(3, 2);
      // 2 botol plastik bersebelahan + 1 kertas di kanan (tidak saling menelan).
      set(o, 0, 128, 320, 120, 260, {0: 0.80}); // plastic kiri (x: 0.106..0.294)
      set(o, 1, 288, 320, 120, 260, {0: 0.72}); // plastic tengah (x: 0.356..0.544)
      set(o, 2, 464, 320, 130, 240, {1: 0.85}); // paper kanan (x: 0.623..0.827)

      final r = YoloWasteClassifier.postprocess(
        o,
        labels: labels,
        numAnchors: 3,
      );
      expect(r.length, 3);
      expect(r.where((d) => d.classIndex == 0).length, 2);
      expect(r.where((d) => d.classIndex == 1).length, 1);
    });

    test('3) 3 objek dengan objek ke-3 kecil & skor 0.15 (Secondary Candidate dominan) -> wajib lolos karena ada Primary Candidate', () {
      const labels = ['paper', 'cardboard', 'battery'];
      final o = blank(3, 3);
      // 2 objek Primary kuat
      set(o, 0, 140, 260, 160, 200, {0: 0.85});
      set(o, 1, 460, 260, 180, 220, {1: 0.74});
      // Objek ke-3 kecil (baterai 36x36 -> w=0.056, h=0.056, area=0.0031) skor 0.15
      // dengan dominasi jelas (0.15 vs 0.02 -> dom=7.3, share=0.83)
      set(o, 2, 300, 520, 36, 36, {2: 0.15, 0: 0.02, 1: 0.01});

      final r = YoloWasteClassifier.postprocess(
        o,
        labels: labels,
        numAnchors: 3,
      );
      expect(r.length, 3);
      final battery = r.firstWhere((d) => d.classIndex == 2);
      expect(battery.isSecondary, isTrue);
      expect(battery.rawScore, closeTo(0.15, 1e-9));
      expect(battery.score, greaterThanOrEqualTo(0.62));
    });

    test('4) Frame kosong / negative background (hanya noise rendah 0.15 tanpa Primary Candidate) -> 0 deteksi valid', () {
      const labels = ['paper', 'cardboard', 'battery'];
      final o = blank(2, 3);
      // Noise rendah 0.15 pada meja/ruangan kosong tanpa Primary Candidate >= 0.20
      set(o, 0, 220, 320, 120, 120, {2: 0.15, 0: 0.02, 1: 0.01});
      set(o, 1, 440, 320, 100, 100, {1: 0.14, 0: 0.01});

      final r = YoloWasteClassifier.postprocess(
        o,
        labels: labels,
        numAnchors: 2,
      );
      // Tidak ada satu pun deteksi valid (>= 0.60 / >= 0.20); hanya fallback tidak yakin (< 0.20).
      final validDetections = r.where((d) => d.score >= 0.20).toList();
      expect(validDetections, isEmpty);
      expect(r.single.score, closeTo(0.15, 1e-9));
    });
  });

  group('residualZones (Pass 2 Multi-Region)', () {
    test('1 objek di kiri menghasilkan zona kanan di luar pusat objek', () {
      final zones = YoloWasteClassifier.residualZones(const [
        Rect.fromLTRB(0.05, 0.20, 0.40, 0.80),
      ]);
      expect(zones, isNotEmpty);
      expect(zones.length, lessThanOrEqualTo(2));
      for (final z in zones) {
        expect(z.width, greaterThanOrEqualTo(0.32));
        expect(z.height, greaterThanOrEqualTo(0.32));
      }
    });

    test('2 objek di separuh atas menghasilkan zona kosong di separuh bawah', () {
      final zones = YoloWasteClassifier.residualZones(const [
        Rect.fromLTRB(0.05, 0.08, 0.42, 0.42),
        Rect.fromLTRB(0.55, 0.08, 0.92, 0.42),
      ]);
      expect(zones, isNotEmpty);
      expect(zones.first.top, greaterThanOrEqualTo(0.39));
      expect(zones.first.bottom, closeTo(1.0, 1e-9));
    });

    test('0 objek -> tidak menjalankan Pass 2 (empty list)', () {
      expect(YoloWasteClassifier.residualZones(const []), isEmpty);
    });
  });
}
