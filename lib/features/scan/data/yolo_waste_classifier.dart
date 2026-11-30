import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../../core/constants/ml_config.dart';
import '../../../core/waste/waste_types.dart';
import '../domain/classification_result.dart';
import '../domain/waste_classifier.dart';

/// Klasifikasi sampah multi-objek (3+ objek andal) memakai YOLOv8n V4 TFLite
/// (Domain-Adapted 3:4 Portrait & Transparency Optimized).
///
/// Alur: decode + letterbox RGB(114,114,114) 640x640 (isolate) -> Pass 1 ->
/// evaluasi 8400 anchor (Dual-Tier Primary/Secondary + Guarded Transparency
/// Assist) -> Same-Class Merge ketat -> Box-Relative Class-Agnostic NMS ->
/// (jika 1-2 objek) Pass 2 Multi-Region Residual Scan (maks 2 crop, 1x decode)
/// -> Global Merge + NMS -> Kalibrasi jujur.
///
/// Input  : [1, 3, 640, 640] (NCHW) atau [1, 640, 640, 3] (NHWC), Float32 0..1.
/// Output : [1, 16, 8400] atau [1, 8400, 16] -> 4 bbox (xc, yc, w, h) + 12 skor.
class YoloWasteClassifier implements WasteClassifier {
  static const String modelAsset = 'assets/models/pilahin_yolov8n.tflite';
  static const String labelsAsset = 'assets/models/labels.txt';
  static const int inputSize = 640;

  // --- Evaluasi anchor (selaras validasi V4: conf=0.20, agnostic_nms=True) ---
  static const double minRawScore = 0.20;
  static const double pass2MinRawScore = 0.18;
  static const double clothesFactor = 0.90;
  static const double paperOverCardboardRatio = 0.45;
  static const double minBoxSide = 0.025;
  static const double minBoxArea = 0.0012;
  static const double giantBoxArea = 0.80;
  static const double giantBoxPenalty = 0.55;
  static const int maxCandidates = 150;

  // --- Dual-Tier Secondary Multi-Object Candidate (aman negative background) ---
  static const double secondaryMinRawScore = 0.13;
  static const double secondaryMinDominance = 2.2;
  static const double secondaryMinShare = 0.40;
  static const double secondaryMaxPrimaryIou = 0.15;

  // --- Guarded Transparency Assist (konservatif agar negative background bersih) ---
  static const double assistMinScore = 0.05;
  static const double assistMinDominance = 2.5;
  static const double assistMinShare = 0.45;
  static const double assistMinArea = 0.04;
  static const double assistMaxArea = 0.65;
  static const double assistEffMin = 0.24;
  static const double assistEffMax = 0.58;
  static const Set<String> transparentClasses = {
    'plastic',
    'white-glass',
    'green-glass',
    'brown-glass',
  };

  // --- Tahap A: Same-class merge (ketat agar 2 objek sekelas tidak melebur) ---
  static const double mergeIou = 0.30;
  static const double mergeContainment = 0.65;
  static const double mergeCenterDiagRatio = 0.40;
  static const double mergeMaxArea = 0.65;

  // --- Tahap B: Box-Relative Class-Agnostic Spatial NMS ---
  static const double nmsIou = 0.48;
  static const double nmsContainment = 0.72;
  static const double nmsCenterDiagRatio = 0.32;
  static const int maxDetections = 5;

  // --- Kalibrasi jujur ---
  static const double confidentEffectiveScore = 0.22;

  // --- Tahap C: Multi-Region Residual Scan (Pass 2, maks 2 crop) ---
  static const double residualMinSide = 0.32;
  static const double residualContextPad = 0.025;
  static const double residualMaxCoverage = 0.20;
  static const int maxResidualZones = 2;

  Interpreter? _interpreter;
  List<String>? _labels;
  Future<void>? _loading;
  bool _channelsFirst = true;

  /// Buffer output yang dipakai ulang lintas inferensi untuk meminimalkan alokasi GC.
  Float32List? _outputScratch;

  Future<void> _ensureLoaded() {
    return _loading ??= _load().catchError((Object e) {
      _loading = null; // izinkan percobaan ulang
      throw e;
    });
  }

  Future<void> _load() async {
    final labelsRaw = await rootBundle.loadString(labelsAsset);
    _labels = labelsRaw
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final options = InterpreterOptions()..threads = 4;
    final interpreter = await Interpreter.fromAsset(
      modelAsset,
      options: options,
    );
    final inShape = interpreter.getInputTensor(0).shape;
    _channelsFirst = inShape.length == 4 && inShape[1] == 3 && inShape[3] != 3;
    interpreter.allocateTensors();
    _interpreter = interpreter;
  }

  /// Satu kali inferensi menggunakan scratch buffer yang dipakai ulang.
  /// Penting: hasil harus selesai diekstrak menjadi `YoloDetection` sebelum
  /// pemanggilan `_infer` berikutnya.
  List<List<double>> _infer(
    Float32List input, {
    required int numAttrs,
    required int numAnchors,
    required bool outputChannelsFirst,
  }) {
    final interpreter = _interpreter!;
    interpreter.getInputTensor(0).setTo(
      input.buffer.asUint8List(input.offsetInBytes, input.lengthInBytes),
    );
    interpreter.invoke();

    final bytes = interpreter.getOutputTensor(0).data;
    final totalFloats = numAttrs * numAnchors;
    final scratch =
        (_outputScratch != null && _outputScratch!.length == totalFloats)
        ? _outputScratch!
        : (_outputScratch = Float32List(totalFloats));
    scratch.setAll(
      0,
      bytes.buffer.asFloat32List(bytes.offsetInBytes, totalFloats),
    );

    if (outputChannelsFirst) {
      return List<List<double>>.generate(
        numAttrs,
        (attr) => Float32List.sublistView(
          scratch,
          attr * numAnchors,
          (attr + 1) * numAnchors,
        ),
        growable: false,
      );
    }
    return List<List<double>>.generate(numAttrs, (attr) {
      final row = Float32List(numAnchors);
      for (var a = 0; a < numAnchors; a++) {
        row[a] = scratch[a * numAttrs + attr];
      }
      return row;
    }, growable: false);
  }

  @override
  Future<ClassificationResult> classify(String imagePath) async {
    await _ensureLoaded();
    final interpreter = _interpreter!;
    final labels = _labels!;

    final inShape = interpreter.getInputTensor(0).shape;
    final outShape = interpreter.getOutputTensor(0).shape;
    final numAttrs = 4 + labels.length;
    final outputChannelsFirst = outShape.length >= 3 && outShape[1] == numAttrs;
    final numAnchors = outShape.length >= 3
        ? (outputChannelsFirst ? outShape[2] : outShape[1])
        : 8400;
    final channelsFirst = _channelsFirst;

    final total = Stopwatch()..start();

    // Pass 1: decode + bakeOrientation + letterbox RGB(114,114,114) di isolate.
    final prepWatch = Stopwatch()..start();
    final tile = await Isolate.run(
      () => _preprocessSingle(imagePath, channelsFirst),
    );
    prepWatch.stop();

    final inferWatch = Stopwatch()..start();
    final output = _infer(
      tile.input,
      numAttrs: numAttrs,
      numAnchors: numAnchors,
      outputChannelsFirst: outputChannelsFirst,
    );
    inferWatch.stop();
    debugPrint(
      '[YoloV4] Shapes: in=$inShape out=$outShape | '
      'Preprocess=${prepWatch.elapsedMilliseconds}ms Infer=${inferWatch.elapsedMilliseconds}ms | '
      'Letterbox=${tile.newWidth}x${tile.newHeight} pad=(${tile.padX},${tile.padY})',
    );
    debugPrint(
      '[YoloV4] Top 3 Raw Class Scores (Pass 1): ${_top3(output, labels, numAnchors)}',
    );

    // Evaluasi 8400 anchor Pass 1 (Dual-Tier Primary + Secondary).
    final extracted = extractCandidates(
      output,
      labels: labels,
      numAnchors: numAnchors,
      padX: tile.padX,
      padY: tile.padY,
      newWidth: tile.newWidth,
      newHeight: tile.newHeight,
      roi: tile.roi,
    );

    final pass1Stats = YoloPostprocessStats();
    var detections = finalizeDetections(
      extracted.primary,
      secondaryCandidates: extracted.secondary,
      fallbackBest: extracted.best,
      stats: pass1Stats,
    );

    final validPass1Count = detections
        .where((d) => d.effectiveScore >= minRawScore)
        .length;
    debugPrint(
      '[YoloV4] Pass 1 Candidates: primaryRaw=${extracted.primary.length}, '
      'secondaryRaw=${extracted.secondary.length} -> kept=$validPass1Count | '
      'merged=${pass1Stats.mergedCount}, '
      'nmsDrop(iou=${pass1Stats.droppedIou}, cont=${pass1Stats.droppedContainment}, '
      'center=${pass1Stats.droppedCenter})',
    );

    // Pass 2: Multi-Region Residual Scan — aktif HANYA saat Pass 1 menemukan 1 atau 2 objek.
    // 0 objek -> skip (negative background aman); >= 3 objek -> skip (instan).
    var pass2Executed = false;
    if (validPass1Count == 1 || validPass1Count == 2) {
      final pass1Boxes = [for (final d in detections) d.box];
      final zones = residualZones(pass1Boxes);
      if (zones.isNotEmpty) {
        pass2Executed = true;
        final pass2Watch = Stopwatch()..start();

        // Decode gambar SEKALI untuk seluruh zona Pass 2 (maks 2 crop).
        final zoneTiles = await Isolate.run(
          () => _preprocessZones(imagePath, zones, channelsFirst),
        );

        final combinedPrimary = <YoloDetection>[...extracted.primary];
        final combinedSecondary = <YoloDetection>[...extracted.secondary];
        var pass2RawNew = 0;

        for (final zTile in zoneTiles) {
          final zOut = _infer(
            zTile.input,
            numAttrs: numAttrs,
            numAnchors: numAnchors,
            outputChannelsFirst: outputChannelsFirst,
          );
          final zExtract = extractCandidates(
            zOut,
            labels: labels,
            numAnchors: numAnchors,
            padX: zTile.padX,
            padY: zTile.padY,
            newWidth: zTile.newWidth,
            newHeight: zTile.newHeight,
            roi: zTile.roi,
            minPrimaryScore: pass2MinRawScore,
          );
          for (final c in zExtract.primary) {
            // Angkat kandidat Pass 2 yang lolos >= 0.18 agar konsisten dengan
            // kalibrasi valid (>= 0.22) bila terpisah dari objek Pass 1.
            final eff = c.effectiveScore < confidentEffectiveScore
                ? confidentEffectiveScore
                : c.effectiveScore;
            combinedPrimary.add(
              YoloDetection(
                c.box,
                eff,
                c.classIndex,
                rawScore: c.rawScore,
                effectiveScore: eff,
                dominanceRatio: c.dominanceRatio,
              ),
            );
            pass2RawNew++;
          }
          combinedSecondary.addAll(zExtract.secondary);
        }

        final globalStats = YoloPostprocessStats();
        final mergedDetections = finalizeDetections(
          combinedPrimary,
          secondaryCandidates: combinedSecondary,
          fallbackBest: extracted.best,
          stats: globalStats,
        );
        final addedCount = mergedDetections.length - detections.length;
        detections = mergedDetections;
        pass2Watch.stop();

        final zoneSummary = zones.map(_fmtRect).join(' & ');
        debugPrint(
          '[YoloV4] Pass 2 Residual ($zoneSummary): ${pass2Watch.elapsedMilliseconds}ms | '
          'rawNew=$pass2RawNew, addedObjects=${math.max(0, addedCount)}, '
          'globalMerged=${globalStats.mergedCount}, '
          'globalNmsDrop(iou=${globalStats.droppedIou}, cont=${globalStats.droppedContainment}, '
          'center=${globalStats.droppedCenter})',
        );
      }
    }

    total.stop();
    debugPrint(
      '[YoloV4] Final (${total.elapsedMilliseconds}ms, pass2=$pass2Executed, '
      'totalObjek=${detections.length}):',
    );
    for (final d in detections) {
      debugPrint(
        '[YoloV4]  - ${labels[d.classIndex]} | '
        'raw=${(d.rawScore * 100).toStringAsFixed(1)}% | '
        'eff=${(d.effectiveScore * 100).toStringAsFixed(1)}% | '
        'displayConf=${(d.score * 100).toStringAsFixed(1)}% | '
        'tier=${d.isSecondary ? "secondary" : "primary"} | '
        'LTRB=${_fmtRect(d.box)}',
      );
    }

    // Thumbnail semua objek dalam 1x decode.
    final timestamp = DateTime.now();
    final tmpDir = (await getTemporaryDirectory()).path;
    final cropSpecs = <({int index, Rect box, String outPath})>[];
    for (var i = 0; i < detections.length; i++) {
      if (WasteType.fromLabelKey(labels[detections[i].classIndex]) == null) {
        continue;
      }
      cropSpecs.add((
        index: i,
        box: detections[i].box,
        outPath:
            '$tmpDir${Platform.pathSeparator}'
            'crop_${timestamp.millisecondsSinceEpoch}_$i.jpg',
      ));
    }
    var cropPaths = <int, String?>{};
    if (cropSpecs.isNotEmpty) {
      try {
        cropPaths = await Isolate.run(
          () => _cropBatchAndSave(imagePath, cropSpecs),
        );
      } catch (_) {
        cropPaths = {};
      }
    }

    final results = <ClassificationResult>[];
    for (var i = 0; i < detections.length; i++) {
      final d = detections[i];
      final wasteType = WasteType.fromLabelKey(labels[d.classIndex]);
      if (wasteType == null) continue;
      results.add(
        ClassificationResult(
          wasteType: wasteType,
          confidence: d.score,
          imagePath: imagePath,
          isUncertain: d.score < MlConfig.lowConfidenceThreshold,
          timestamp: timestamp,
          boundingBox: d.box,
          croppedImagePath: cropPaths[i],
          imageAspectRatio: tile.imageAspectRatio,
        ),
      );
    }
    if (results.isEmpty) {
      throw StateError('Model tidak menghasilkan prediksi');
    }
    return results.first.withDetections(results);
  }

  static String _fmtRect(Rect r) =>
      '(${r.left.toStringAsFixed(3)}, ${r.top.toStringAsFixed(3)}, '
      '${r.right.toStringAsFixed(3)}, ${r.bottom.toStringAsFixed(3)})';

  static String _top3(
    List<List<double>> output,
    List<String> labels,
    int numAnchors,
  ) {
    final maxPerClass = List<double>.filled(labels.length, 0.0);
    for (var c = 0; c < labels.length; c++) {
      final row = output[4 + c];
      for (var a = 0; a < numAnchors; a++) {
        if (row[a] > maxPerClass[c]) maxPerClass[c] = row[a];
      }
    }
    final idx = List<int>.generate(labels.length, (i) => i)
      ..sort((a, b) => maxPerClass[b].compareTo(maxPerClass[a]));
    return idx
        .take(3)
        .map((i) => '${labels[i]} ${(maxPerClass[i] * 100).toStringAsFixed(1)}%')
        .join(', ');
  }

  /// Kalibrasi jujur:
  /// - `s >= 0.22` -> dipetakan halus & proporsional ke `[0.62 .. 0.96]` (yakin).
  /// - `s < 0.22`  -> dipertahankan apa adanya (`< 0.60`, tidak yakin; dan `< 0.20`
  ///   tidak menggambar bounding box palsu di ResultScreen).
  static double calibrate(double s) {
    if (s < confidentEffectiveScore) return s;
    return (0.62 +
            ((s - confidentEffectiveScore) / (0.85 - confidentEffectiveScore)) *
                0.34)
        .clamp(0.62, 0.96);
  }

  /// Post-processing murni (dapat diuji tanpa model).
  static List<YoloDetection> postprocess(
    List<List<double>> output, {
    required List<String> labels,
    required int numAnchors,
    int padX = 0,
    int padY = 0,
    int newWidth = inputSize,
    int newHeight = inputSize,
    Rect roi = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
  }) {
    final e = extractCandidates(
      output,
      labels: labels,
      numAnchors: numAnchors,
      padX: padX,
      padY: padY,
      newWidth: newWidth,
      newHeight: newHeight,
      roi: roi,
    );
    return finalizeDetections(
      e.primary,
      secondaryCandidates: e.secondary,
      fallbackBest: e.best,
    );
  }

  /// Evaluasi seluruh 8400 anchor dengan Dual-Tier Candidate Threshold:
  /// - `primary`: lolos `top1 >= minPrimaryScore` (default 0.20) atau
  ///   Guarded Transparency Assist.
  /// - `secondary`: `0.13 <= top1 < minPrimaryScore` dengan dominasi jelas
  ///   (`dominance >= 2.2` dan `share >= 0.40`). Hanya boleh diterima di
  ///   [finalizeDetections] bila sudah ada >= 1 Primary Candidate.
  static ({
    List<YoloDetection> primary,
    List<YoloDetection> secondary,
    YoloDetection? best,
  })
  extractCandidates(
    List<List<double>> output, {
    required List<String> labels,
    required int numAnchors,
    int padX = 0,
    int padY = 0,
    int newWidth = inputSize,
    int newHeight = inputSize,
    Rect roi = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
    double minPrimaryScore = minRawScore,
  }) {
    final n = labels.length;
    final lower = [for (final l in labels) l.toLowerCase()];
    final clothesIdx = lower.indexOf('clothes');
    final cardboardIdx = lower.indexOf('cardboard');
    final paperIdx = lower.indexOf('paper');
    final transparent = [for (final l in lower) transparentClasses.contains(l)];

    var maxCoord = 0.0;
    for (var a = 0; a < numAnchors; a++) {
      maxCoord = math.max(maxCoord, math.max(output[2][a], output[3][a]));
    }
    final toCanvas = maxCoord <= 1.5 ? inputSize.toDouble() : 1.0;
    final effW = newWidth > 0 ? newWidth.toDouble() : inputSize.toDouble();
    final effH = newHeight > 0 ? newHeight.toDouble() : inputSize.toDouble();

    final primary = <YoloDetection>[];
    final secondary = <YoloDetection>[];
    YoloDetection? best;
    var bestScore = 0.0;

    for (var a = 0; a < numAnchors; a++) {
      var top1 = -1.0;
      var top2 = 0.0;
      var sum = 0.0;
      var cls = 0;
      for (var c = 0; c < n; c++) {
        var s = output[4 + c][a];
        if (c == clothesIdx) s *= clothesFactor;
        sum += s;
        if (s > top1) {
          top2 = top1 < 0 ? 0.0 : top1;
          top1 = s;
          cls = c;
        } else if (s > top2) {
          top2 = s;
        }
      }
      if (top1 <= 0) continue;

      // Tie-breaker ringan: kertas bergaris di meja kayu tidak terbaca kardus.
      if (cls == cardboardIdx && paperIdx >= 0) {
        final p = output[4 + paperIdx][a];
        if (p >= paperOverCardboardRatio * top1) {
          top2 = top1;
          top1 = p;
          cls = paperIdx;
        }
      }

      final dominance = top1 / (top2 + 0.0005);
      final share = top1 / (sum + 0.0001);

      final isPrimaryNormal = top1 >= minPrimaryScore;
      final isAssistEligible =
          !isPrimaryNormal &&
          transparent[cls] &&
          top1 >= assistMinScore &&
          dominance >= assistMinDominance &&
          share >= assistMinShare;
      final isSecondaryEligible =
          !isPrimaryNormal &&
          !isAssistEligible &&
          top1 >= secondaryMinRawScore &&
          dominance >= secondaryMinDominance &&
          share >= secondaryMinShare;

      if (!isPrimaryNormal &&
          !isAssistEligible &&
          !isSecondaryEligible &&
          top1 <= bestScore) {
        continue;
      }

      final xc = output[0][a] * toCanvas;
      final yc = output[1][a] * toCanvas;
      final bw = output[2][a] * toCanvas;
      final bh = output[3][a] * toCanvas;
      final tl = (((xc - bw / 2.0) - padX) / effW).clamp(0.0, 1.0);
      final tt = (((yc - bh / 2.0) - padY) / effH).clamp(0.0, 1.0);
      final tr = (((xc + bw / 2.0) - padX) / effW).clamp(0.0, 1.0);
      final tb = (((yc + bh / 2.0) - padY) / effH).clamp(0.0, 1.0);
      final left = (roi.left + tl * roi.width).clamp(0.0, 1.0);
      final top = (roi.top + tt * roi.height).clamp(0.0, 1.0);
      final right = (roi.left + tr * roi.width).clamp(0.0, 1.0);
      final bottom = (roi.top + tb * roi.height).clamp(0.0, 1.0);
      final w = right - left;
      final h = bottom - top;
      final boxArea = w * h;
      if (w < minBoxSide || h < minBoxSide || boxArea < minBoxArea) continue;

      final penalty = boxArea > giantBoxArea ? giantBoxPenalty : 1.0;
      final box = Rect.fromLTRB(left, top, right, bottom);
      final rawWithPenalty = top1 * penalty;

      if (rawWithPenalty > bestScore) {
        bestScore = rawWithPenalty;
        best = YoloDetection(
          box,
          rawWithPenalty,
          cls,
          rawScore: rawWithPenalty,
          effectiveScore: rawWithPenalty,
          dominanceRatio: dominance,
        );
      }

      if (isPrimaryNormal) {
        if (rawWithPenalty >= minPrimaryScore) {
          primary.add(
            YoloDetection(
              box,
              rawWithPenalty,
              cls,
              rawScore: rawWithPenalty,
              effectiveScore: rawWithPenalty,
              dominanceRatio: dominance,
            ),
          );
        } else if (rawWithPenalty >= secondaryMinRawScore &&
            dominance >= secondaryMinDominance &&
            share >= secondaryMinShare) {
          secondary.add(
            YoloDetection(
              box,
              rawWithPenalty,
              cls,
              rawScore: rawWithPenalty,
              effectiveScore: rawWithPenalty,
              dominanceRatio: dominance,
              isSecondary: true,
            ),
          );
        }
      } else if (isAssistEligible &&
          boxArea >= assistMinArea &&
          boxArea <= assistMaxArea) {
        final t =
            (0.5 * ((share - assistMinShare) / (1.0 - assistMinShare)) +
                    0.5 * ((dominance - assistMinDominance) / 6.0))
                .clamp(0.0, 1.0);
        final eff = (assistEffMin + (assistEffMax - assistEffMin) * t) * penalty;
        if (eff >= minPrimaryScore) {
          primary.add(
            YoloDetection(
              box,
              eff,
              cls,
              rawScore: rawWithPenalty,
              effectiveScore: eff,
              dominanceRatio: dominance,
            ),
          );
        }
      } else if (isSecondaryEligible && rawWithPenalty >= secondaryMinRawScore) {
        secondary.add(
          YoloDetection(
            box,
            rawWithPenalty,
            cls,
            rawScore: rawWithPenalty,
            effectiveScore: rawWithPenalty,
            dominanceRatio: dominance,
            isSecondary: true,
          ),
        );
      }
    }

    primary.sort((a, b) => b.score.compareTo(a.score));
    if (primary.length > maxCandidates) {
      primary.removeRange(maxCandidates, primary.length);
    }
    secondary.sort((a, b) => b.score.compareTo(a.score));
    if (secondary.length > maxCandidates) {
      secondary.removeRange(maxCandidates, secondary.length);
    }
    return (primary: primary, secondary: secondary, best: best);
  }

  /// Tahap A (Same-Class Merge) -> Tahap B (Box-Relative Class-Agnostic NMS) ->
  /// Penggabungan Context-Aware Secondary Candidates -> Kalibrasi jujur.
  ///
  /// Aturan keamanan Negative Background: [secondaryCandidates] HANYA boleh
  /// masuk jika terdapat minimal 1 objek dari [primaryCandidates] DAN posisi
  /// kandidat secondary terpisah dari seluruh objek primary (`IoU < 0.15`).
  static List<YoloDetection> finalizeDetections(
    List<YoloDetection> primaryCandidates, {
    List<YoloDetection> secondaryCandidates = const [],
    YoloDetection? fallbackBest,
    YoloPostprocessStats? stats,
  }) {
    if (primaryCandidates.isEmpty) {
      // Tidak ada Primary Candidate -> buang semua Secondary Candidate agar
      // meja/ruangan kosong tetap menghasilkan 0 deteksi valid.
      if (fallbackBest == null) return const [];
      return [_calibrated(fallbackBest)];
    }

    final keptPrimary = nms(
      mergeSameClass(primaryCandidates, stats: stats),
      stats: stats,
    );
    if (keptPrimary.isEmpty) {
      if (fallbackBest == null) return const [];
      return [_calibrated(fallbackBest)];
    }

    // Saring Secondary Candidates yang terpisah spasial dari semua Primary (IoU < 0.15).
    final acceptedSecondary = <YoloDetection>[];
    if (secondaryCandidates.isNotEmpty) {
      final filteredSec = [
        for (final s in secondaryCandidates)
          if (keptPrimary.every(
            (p) => _iou(p.box, s.box) < secondaryMaxPrimaryIou,
          ))
            s,
      ];
      if (filteredSec.isNotEmpty) {
        final mergedSec = nms(
          mergeSameClass(filteredSec, stats: stats),
          stats: stats,
        );
        for (final s in mergedSec) {
          // Pastikan juga tidak melanggar Box-Relative NMS terhadap primary.
          final collidesWithPrimary = keptPrimary.any(
            (p) => _nmsConflictReason(p.box, s.box) != null,
          );
          if (collidesWithPrimary) continue;
          // Angkat skor efektif secara konservatif ke 0.22..0.28 agar tampil
          // valid & terkalibrasi (62%..65%), sambil menjaga rawScore asli.
          final t =
              ((s.rawScore - secondaryMinRawScore) /
                      (minRawScore - secondaryMinRawScore))
                  .clamp(0.0, 1.0);
          final liftedEff = confidentEffectiveScore + 0.06 * t;
          acceptedSecondary.add(
            YoloDetection(
              s.box,
              liftedEff,
              s.classIndex,
              rawScore: s.rawScore,
              effectiveScore: liftedEff,
              dominanceRatio: s.dominanceRatio,
              isSecondary: true,
            ),
          );
        }
      }
    }

    final allKept = nms([...keptPrimary, ...acceptedSecondary], stats: stats);
    final result = <YoloDetection>[];
    for (final d in allKept) {
      if (result.isNotEmpty && d.effectiveScore < minRawScore) continue;
      result.add(_calibrated(d));
      if (result.length >= maxDetections) break;
    }
    return result;
  }

  static YoloDetection _calibrated(YoloDetection d) => YoloDetection(
    d.box,
    calibrate(d.effectiveScore),
    d.classIndex,
    rawScore: d.rawScore,
    effectiveScore: d.effectiveScore,
    dominanceRatio: d.dominanceRatio,
    isSecondary: d.isSecondary,
  );

  /// Tahap A: Same-Class Box Merging yang diperketat agar 2 benda sekelas yang
  /// berdekatan tidak melebur jadi 1. Hanya gabung bila:
  /// `IoU > 0.30` ATAU (`containment > 0.65` DAN `centerDist < 0.40 * min(diagA, diagB)`),
  /// dengan syarat luas gabungan `<= 0.65`.
  static List<YoloDetection> mergeSameClass(
    List<YoloDetection> input, {
    YoloPostprocessStats? stats,
  }) {
    final list = [...input]..sort((a, b) => b.score.compareTo(a.score));
    var changed = true;
    while (changed) {
      changed = false;
      outer:
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          final a = list[i];
          final b = list[j];
          if (a.classIndex != b.classIndex) continue;
          if (!_shouldMerge(a.box, b.box)) continue;
          final union = Rect.fromLTRB(
            math.min(a.box.left, b.box.left),
            math.min(a.box.top, b.box.top),
            math.max(a.box.right, b.box.right),
            math.max(a.box.bottom, b.box.bottom),
          );
          if (union.width * union.height > mergeMaxArea) continue;
          final bestEff = math.max(a.effectiveScore, b.effectiveScore);
          list[i] = YoloDetection(
            union,
            math.max(a.score, b.score),
            a.classIndex,
            rawScore: math.max(a.rawScore, b.rawScore),
            effectiveScore: bestEff,
            dominanceRatio: math.max(a.dominanceRatio, b.dominanceRatio),
            isSecondary: a.isSecondary && b.isSecondary,
          );
          list.removeAt(j);
          stats?.mergedCount++;
          changed = true;
          break outer;
        }
      }
    }
    list.sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  static bool _shouldMerge(Rect a, Rect b) {
    if (_iou(a, b) > mergeIou) return true;
    final maxCont = math.max(_containment(a, b), _containment(b, a));
    if (maxCont > mergeContainment) {
      final minDiag = math.min(_diagonal(a), _diagonal(b));
      if (_centerDistance(a, b) < mergeCenterDiagRatio * minDiag) {
        return true;
      }
    }
    return false;
  }

  /// Tahap B: Box-Relative Class-Agnostic Spatial NMS.
  /// Kandidat B dihapus oleh A (meskipun beda kelas) HANYA JIKA salah satu terpenuhi:
  /// 1. `IoU(A, B) > 0.48`
  /// 2. `containment(A, B) > 0.72` (dua arah)
  /// 3. `centerDistance(A, B) < 0.32 * min(diagA, diagB)`
  static List<YoloDetection> nms(
    List<YoloDetection> input, {
    YoloPostprocessStats? stats,
  }) {
    final sorted = [...input]..sort((a, b) => b.score.compareTo(a.score));
    final kept = <YoloDetection>[];
    for (final d in sorted) {
      String? conflict;
      for (final k in kept) {
        conflict = _nmsConflictReason(k.box, d.box);
        if (conflict != null) break;
      }
      if (conflict == null) {
        kept.add(d);
      } else if (stats != null) {
        if (conflict == 'iou') {
          stats.droppedIou++;
        } else if (conflict == 'containment') {
          stats.droppedContainment++;
        } else {
          stats.droppedCenter++;
        }
      }
    }
    return kept;
  }

  static String? _nmsConflictReason(Rect a, Rect b) {
    if (_iou(a, b) > nmsIou) return 'iou';
    if (_containment(a, b) > nmsContainment ||
        _containment(b, a) > nmsContainment) {
      return 'containment';
    }
    final minDiag = math.min(_diagonal(a), _diagonal(b));
    if (_centerDistance(a, b) < nmsCenterDiagRatio * minDiag) {
      return 'center';
    }
    return null;
  }

  /// Tahap C: Menghitung maksimal 2 zona kosong terbaik (*Smart Residual Crops*)
  /// di luar kotak-kotak Pass 1 (`width >= 0.32` dan `height >= 0.32`), tanpa
  /// menelan pusat objek Pass 1. Mendukung 1 atau 2 kotak Pass 1.
  static List<Rect> residualZones(List<Rect> pass1Boxes) {
    if (pass1Boxes.isEmpty) return const [];

    var uLeft = 1.0;
    var uTop = 1.0;
    var uRight = 0.0;
    var uBottom = 0.0;
    for (final b in pass1Boxes) {
      if (b.left < uLeft) uLeft = b.left;
      if (b.top < uTop) uTop = b.top;
      if (b.right > uRight) uRight = b.right;
      if (b.bottom > uBottom) uBottom = b.bottom;
    }

    final rawCandidates = <Rect>[
      // 4 sisi luar dari gabungan bbox Pass 1 (dengan context padding tipis 0.025).
      Rect.fromLTRB(0.0, 0.0, 1.0, (uTop + residualContextPad).clamp(0.0, 1.0)),
      Rect.fromLTRB(
        0.0,
        (uBottom - residualContextPad).clamp(0.0, 1.0),
        1.0,
        1.0,
      ),
      Rect.fromLTRB(
        0.0,
        0.0,
        (uLeft + residualContextPad).clamp(0.0, 1.0),
        1.0,
      ),
      Rect.fromLTRB(
        (uRight - residualContextPad).clamp(0.0, 1.0),
        0.0,
        1.0,
        1.0,
      ),
      // Fallback 2-strip vertikal (Atas/Bawah) & horizontal (Kiri/Kanan).
      const Rect.fromLTRB(0.0, 0.0, 1.0, 0.52),
      const Rect.fromLTRB(0.0, 0.48, 1.0, 1.0),
      const Rect.fromLTRB(0.0, 0.0, 0.52, 1.0),
      const Rect.fromLTRB(0.48, 0.0, 1.0, 1.0),
      // Fallback 4 kuadran untuk konfigurasi 2 objek diagonal.
      const Rect.fromLTRB(0.0, 0.0, 0.54, 0.54),
      const Rect.fromLTRB(0.46, 0.0, 1.0, 0.54),
      const Rect.fromLTRB(0.0, 0.46, 0.54, 1.0),
      const Rect.fromLTRB(0.46, 0.46, 1.0, 1.0),
    ];

    final scored = <({Rect zone, double score})>[];
    for (final z in rawCandidates) {
      if (z.width < residualMinSide || z.height < residualMinSide) continue;
      // Pastikan zona tidak menelan titik pusat objek Pass 1 mana pun.
      var swallowsCenter = false;
      var coveredArea = 0.0;
      for (final b in pass1Boxes) {
        final cx = (b.left + b.right) / 2.0;
        final cy = (b.top + b.bottom) / 2.0;
        if (cx >= z.left && cx <= z.right && cy >= z.top && cy <= z.bottom) {
          swallowsCenter = true;
          break;
        }
        final inter = z.intersect(b);
        if (inter.width > 0 && inter.height > 0) {
          coveredArea += inter.width * inter.height;
        }
      }
      if (swallowsCenter) continue;

      final zArea = z.width * z.height;
      final coverage = (coveredArea / zArea).clamp(0.0, 1.0);
      if (coverage >= residualMaxCoverage) continue;

      scored.add((zone: z, score: zArea * (1.0 - coverage)));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    final selected = <Rect>[];
    for (final item in scored) {
      if (selected.any((s) => _iou(s, item.zone) >= 0.35)) continue;
      selected.add(item.zone);
      if (selected.length >= maxResidualZones) break;
    }
    return selected;
  }

  static double _diagonal(Rect r) =>
      math.sqrt(r.width * r.width + r.height * r.height);

  static double _iou(Rect a, Rect b) {
    final inter = a.intersect(b);
    if (inter.width <= 0 || inter.height <= 0) return 0.0;
    final ia = inter.width * inter.height;
    final union = a.width * a.height + b.width * b.height - ia;
    return union <= 0 ? 0.0 : ia / union;
  }

  /// Porsi luas [inner] yang berada di dalam [outer].
  static double _containment(Rect outer, Rect inner) {
    final inter = outer.intersect(inner);
    if (inter.width <= 0 || inter.height <= 0) return 0.0;
    final area = inner.width * inner.height;
    return area <= 0 ? 0.0 : (inter.width * inter.height) / area;
  }

  static double _centerDistance(Rect a, Rect b) {
    final dx = (a.left + a.right) / 2.0 - (b.left + b.right) / 2.0;
    final dy = (a.top + a.bottom) / 2.0 - (b.top + b.bottom) / 2.0;
    return math.sqrt(dx * dx + dy * dy);
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _outputScratch = null;
    _loading = null;
  }
}

/// Statistik diagnostik merge & NMS untuk logging multi-objek.
class YoloPostprocessStats {
  int mergedCount = 0;
  int droppedIou = 0;
  int droppedContainment = 0;
  int droppedCenter = 0;
}

/// Satu kandidat/hasil deteksi.
class YoloDetection {
  final Rect box; // ternormalisasi 0..1 terhadap gambar asli

  /// Skor tampilan: efektif sebelum kalibrasi pada kandidat, dan confidence
  /// terkalibrasi (`displayConfidence`) pada hasil akhir.
  final double score;
  final int classIndex;

  /// Skor asli model V4 (setelah penalti kotak raksasa bila berlaku).
  final double rawScore;

  /// Skor efektif sebelum kalibrasi (sama dengan [rawScore], hasil Guarded
  /// Transparency Assist, atau lift Secondary Multi-Object Candidate).
  final double effectiveScore;
  final double dominanceRatio;

  /// Penanda apakah berasal dari Secondary Multi-Object Tier (`0.13..0.199`).
  final bool isSecondary;

  const YoloDetection(
    this.box,
    this.score,
    this.classIndex, {
    this.rawScore = 0,
    double? effectiveScore,
    this.dominanceRatio = 1.0,
    this.isSecondary = false,
  }) : effectiveScore = effectiveScore ?? score;
}

class _TileInput {
  final Float32List input;
  final int padX;
  final int padY;
  final int newWidth;
  final int newHeight;
  final Rect roi; // area di dalam gambar utuh (0..1)
  final double imageAspectRatio; // lebar / tinggi gambar utuh (setelah EXIF)

  const _TileInput({
    required this.input,
    required this.padX,
    required this.padY,
    required this.newWidth,
    required this.newHeight,
    required this.roi,
    required this.imageAspectRatio,
  });
}

/// Decode (sekali) + bakeOrientation + letterbox RGB(114, 114, 114) 640x640
/// untuk seluruh gambar (Pass 1).
_TileInput _preprocessSingle(String path, bool channelsFirst) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) {
    throw StateError('Gambar tidak dapat dibaca: $path');
  }
  final image = img.bakeOrientation(decoded);
  return _buildLetterboxTile(
    image,
    const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
    channelsFirst,
  );
}

/// Decode gambar SEKALI untuk seluruh zona Pass 2 (maks 2 crop) agar cepat
/// dan menghindari decode berulang.
List<_TileInput> _preprocessZones(
  String path,
  List<Rect> zones,
  bool channelsFirst,
) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) {
    throw StateError('Gambar tidak dapat dibaca: $path');
  }
  final image = img.bakeOrientation(decoded);
  return [for (final z in zones) _buildLetterboxTile(image, z, channelsFirst)];
}

_TileInput _buildLetterboxTile(
  img.Image image,
  Rect roi,
  bool channelsFirst,
) {
  final origW = image.width;
  final origH = image.height;

  final cropX = (roi.left * origW).round().clamp(0, origW - 1);
  final cropY = (roi.top * origH).round().clamp(0, origH - 1);
  final cropW = (roi.width * origW).round().clamp(1, origW - cropX);
  final cropH = (roi.height * origH).round().clamp(1, origH - cropY);
  final region = (cropX == 0 && cropY == 0 && cropW == origW && cropH == origH)
      ? image
      : img.copyCrop(image, x: cropX, y: cropY, width: cropW, height: cropH);

  const size = YoloWasteClassifier.inputSize;
  final scale = math.min(size / region.width, size / region.height);
  final newW = (region.width * scale).round().clamp(1, size);
  final newH = (region.height * scale).round().clamp(1, size);
  final padX = (size - newW) ~/ 2;
  final padY = (size - newH) ~/ 2;

  final resized = img.copyResize(
    region,
    width: newW,
    height: newH,
    interpolation: img.Interpolation.linear,
  );
  final rgb = resized.getBytes(order: img.ChannelOrder.rgb);

  // Warna bar letterbox standar YOLO RGB(114, 114, 114) sesuai pelatihan V4.
  const pad = 114.0 / 255.0;
  const plane = size * size;
  const inv255 = 1.0 / 255.0;
  final data = Float32List(plane * 3)..fillRange(0, plane * 3, pad);
  var src = 0;
  for (var y = 0; y < newH; y++) {
    final row = (y + padY) * size + padX;
    for (var x = 0; x < newW; x++) {
      final idx = row + x;
      final r = rgb[src] * inv255;
      final g = rgb[src + 1] * inv255;
      final b = rgb[src + 2] * inv255;
      src += 3;
      if (channelsFirst) {
        data[idx] = r;
        data[plane + idx] = g;
        data[2 * plane + idx] = b;
      } else {
        final base = idx * 3;
        data[base] = r;
        data[base + 1] = g;
        data[base + 2] = b;
      }
    }
  }

  return _TileInput(
    input: data,
    padX: padX,
    padY: padY,
    newWidth: newW,
    newHeight: newH,
    roi: Rect.fromLTWH(
      cropX / origW,
      cropY / origH,
      cropW / origW,
      cropH / origH,
    ),
    imageAspectRatio: origH > 0 ? origW / origH : 1.0,
  );
}

/// Potong semua bounding box dengan 1x decode.
Map<int, String?> _cropBatchAndSave(
  String path,
  List<({int index, Rect box, String outPath})> specs,
) {
  final decoded = img.decodeImage(File(path).readAsBytesSync());
  if (decoded == null) return const {};
  final image = img.bakeOrientation(decoded);
  final result = <int, String?>{};
  for (final s in specs) {
    try {
      final x = (s.box.left * image.width).floor().clamp(0, image.width - 1);
      final y = (s.box.top * image.height).floor().clamp(0, image.height - 1);
      final w = ((s.box.right * image.width).ceil() - x).clamp(
        1,
        image.width - x,
      );
      final h = ((s.box.bottom * image.height).ceil() - y).clamp(
        1,
        image.height - y,
      );
      final cropped = img.copyCrop(image, x: x, y: y, width: w, height: h);
      File(s.outPath).writeAsBytesSync(img.encodeJpg(cropped, quality: 85));
      result[s.index] = s.outPath;
    } catch (_) {
      result[s.index] = null;
    }
  }
  return result;
}
