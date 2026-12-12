import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/firebase/scan_doc_id.dart';
import '../../../core/waste/waste_types.dart';
import '../../scan/domain/waste_category.dart';
import '../domain/history_entry.dart';
import '../domain/history_repository.dart';

/// Repository riwayat pengguna akun, berbasis Cloud Firestore.
///
/// Lokasi data: `users/{uid}/scans/{docId}`
/// - Doc ID = `scanKey` tersanitasi ([sanitizeScanDocId]) -> idempotency
///   scan yang sama otomatis (set merge).
/// - Gambar TIDAK diunggah; field `image_path` hanya menyimpan path file
///   lokal di perangkat (sesuai keputusan tim: gambar lokal saja).
/// - `HistoryEntry.id` (int, dipakai UI untuk hapus/restore) adalah posisi
///   urut saat list dimuat (terbaru dulu). Pemetaan intId -> docId
///   disimpan di [_docIdsByIntId]; bila basi, [delete] memuat ulang.
/// - Cache singkat di memori ([_cacheTtl]) mencegah beberapa kueri agregasi
///   beruntun (mis. `historyStatsProvider`) mengunduh seluruh koleksi `scans`
///   berkali-kali, dan langsung dibersihkan pada tiap mutasi.
class FirebaseHistoryRepository implements HistoryRepository {
  FirebaseHistoryRepository(this._firestore, {required this._uid});

  static const Duration _cacheTtl = Duration(seconds: 5);

  final FirebaseFirestore _firestore;
  final String _uid;

  CollectionReference<Map<String, dynamic>> get _scans =>
      _firestore.collection('users').doc(_uid).collection('scans');

  final Map<int, String> _docIdsByIntId = {};
  List<HistoryEntry>? _cachedAll;
  DateTime? _cachedAt;

  bool get _hasFreshCache =>
      _cachedAll != null &&
      _cachedAt != null &&
      DateTime.now().difference(_cachedAt!) < _cacheTtl;

  void _invalidateCache() {
    _cachedAll = null;
    _cachedAt = null;
  }

  Future<List<HistoryEntry>> _getAllCached() async {
    if (_hasFreshCache) return _cachedAll!;
    return getAll();
  }

  @override
  Future<void> add(HistoryEntry entry) async {
    // Doc ID Firestore tidak boleh mengandung '/'; scanKey berisi path
    // gambar, jadi disanitasi (deterministik -> idempotency terjaga).
    final doc = _scans.doc(sanitizeScanDocId(entry.scanKey));
    await doc.set(_toData(entry), SetOptions(merge: true));
    _invalidateCache();
  }

  @override
  Future<List<HistoryEntry>> getAll(
      {WasteCategory? category, String? userId}) async {
    // Filter kategori sengaja TIDAK dilakukan di sisi server:
    // - kombinasi where('category') + orderBy('created_at') menuntut composite
    //   index yang tidak tersedia (menyebabkan FAILED_PRECONDITION);
    // - pemetaan intId -> docId harus selalu dibangun dari daftar lengkap,
    //   kalau tidak `delete` bisa menghapus dokumen yang salah saat filter aktif.
    // Pemfilteran kategori dilakukan di klien oleh [HistoryNotifier.refresh].
    final snapshot = await _scans.orderBy('created_at', descending: true).get();

    _docIdsByIntId.clear();
    final entries = <HistoryEntry>[];
    for (var i = 0; i < snapshot.docs.length; i++) {
      final doc = snapshot.docs[i];
      _docIdsByIntId[i + 1] = doc.id;
      entries.add(_fromDoc(doc, id: i + 1));
    }

    _cachedAll = List.unmodifiable(entries);
    _cachedAt = DateTime.now();
    return entries;
  }

  @override
  Future<void> delete(int id) async {
    var docId = _docIdsByIntId[id];
    if (docId == null) {
      // Pemetaan basi (mis. repository baru dibuat): muat ulang dulu.
      await getAll();
      docId = _docIdsByIntId[id];
      if (docId == null) return;
    }
    await _scans.doc(docId).delete();
    _invalidateCache();
  }

  @override
  Future<void> restore(HistoryEntry entry) async {
    // Pulihkan berdasarkan scanKey (doc ID = scanKey tersanitasi).
    final doc = _scans.doc(sanitizeScanDocId(entry.scanKey));
    await doc.set(_toData(entry), SetOptions(merge: true));
    _invalidateCache();
  }

  @override
  Future<int> count({String? userId}) async {
    final all = await _getAllCached();
    return all.length;
  }

  @override
  Future<Map<WasteCategory, int>> countByCategory({String? userId}) async {
    final all = await _getAllCached();
    var organik = 0;
    var anorganik = 0;
    for (final e in all) {
      // Hanya hasil valid (!isUncertain) yang masuk statistik kategori —
      // konsisten dengan countByWasteType dan FakeHistoryRepository.
      if (e.isUncertain) continue;
      if (e.category == WasteCategory.organik) {
        organik++;
      } else {
        anorganik++;
      }
    }
    return {
      WasteCategory.organik: organik,
      WasteCategory.anorganik: anorganik,
    };
  }

  @override
  Future<List<HistoryEntry>> getBetween({
    String? userId,
    required DateTime start,
    required DateTime end,
  }) async {
    // [start] inklusif, [end] eksklusif; diurutkan terlama dulu (created_at ASC).
    if (_hasFreshCache) {
      return _cachedAll!
          .where((e) =>
              !e.createdAt.isBefore(start) && e.createdAt.isBefore(end))
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }

    // Kueri rentang satu field (`created_at`) tidak memerlukan composite index.
    final snapshot = await _scans
        .where('created_at',
            isGreaterThanOrEqualTo: start.millisecondsSinceEpoch)
        .where('created_at', isLessThan: end.millisecondsSinceEpoch)
        .orderBy('created_at')
        .get();
    return [
      for (var i = 0; i < snapshot.docs.length; i++)
        _fromDoc(snapshot.docs[i], id: i + 1),
    ];
  }

  @override
  Future<Map<WasteType, int>> countByWasteType({String? userId}) async {
    final all = await _getAllCached();
    final counts = <WasteType, int>{};
    for (final e in all) {
      if (e.isUncertain) continue;
      final type = e.wasteType;
      if (type == null) continue;
      counts[type] = (counts[type] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Future<int> sumPointsEarned({String? userId}) async {
    final all = await _getAllCached();
    var total = 0;
    for (final e in all) {
      total += e.pointsEarned;
    }
    return total;
  }

  @override
  Future<bool> hasScannedWasteTypeOn({
    String? userId,
    required WasteType wasteType,
    required DateTime day,
  }) async {
    // Jendela satu hari lokal: pakai kueri rentang agar tidak mengunduh
    // seluruh riwayat saat cache kosong (mis. di loop multi-objek).
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final dayEntries = await getBetween(
      userId: userId,
      start: start,
      end: end,
    );
    return dayEntries.any((e) => !e.isUncertain && e.wasteType == wasteType);
  }

  Map<String, dynamic> _toData(HistoryEntry entry) {
    final map = entry.toMap();
    map.remove('id'); // doc ID Firestore = scanKey
    map['user_id'] = _uid;
    return map;
  }

  HistoryEntry _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc,
      {required int id}) {
    final data = Map<String, dynamic>.from(doc.data()!);
    data['id'] = id;
    data['user_id'] ??= _uid;
    return HistoryEntry.fromMap(data);
  }
}
