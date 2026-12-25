import 'package:flutter/material.dart';

/// Model item voucher pada katalog penukaran poin.
class Voucher {
  final String id;
  final String title;
  final String partner;
  final String description;
  final int pointsCost;
  final String category;
  final int validityDays;
  final Color accentColor;
  final IconData icon;

  const Voucher({
    required this.id,
    required this.title,
    required this.partner,
    required this.description,
    required this.pointsCost,
    required this.category,
    this.validityDays = 30,
    required this.accentColor,
    required this.icon,
  });
}

/// Model voucher yang sudah berhasil ditukar oleh pengguna.
class RedeemedVoucher {
  final String id;
  final String voucherId;
  final String title;
  final String partner;
  final String code;
  final int pointsSpent;
  final DateTime redeemedAt;
  final DateTime expiresAt;
  final bool isUsed;

  const RedeemedVoucher({
    required this.id,
    required this.voucherId,
    required this.title,
    required this.partner,
    required this.code,
    required this.pointsSpent,
    required this.redeemedAt,
    required this.expiresAt,
    this.isUsed = false,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  RedeemedVoucher copyWith({bool? isUsed}) {
    return RedeemedVoucher(
      id: id,
      voucherId: voucherId,
      title: title,
      partner: partner,
      code: code,
      pointsSpent: pointsSpent,
      redeemedAt: redeemedAt,
      expiresAt: expiresAt,
      isUsed: isUsed ?? this.isUsed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'voucherId': voucherId,
      'title': title,
      'partner': partner,
      'code': code,
      'pointsSpent': pointsSpent,
      'redeemedAt': redeemedAt.millisecondsSinceEpoch,
      'expiresAt': expiresAt.millisecondsSinceEpoch,
      'isUsed': isUsed,
    };
  }

  factory RedeemedVoucher.fromMap(Map<String, dynamic> map) {
    return RedeemedVoucher(
      id: map['id'] as String,
      voucherId: map['voucherId'] as String,
      title: map['title'] as String,
      partner: map['partner'] as String,
      code: map['code'] as String,
      pointsSpent: (map['pointsSpent'] as num).toInt(),
      redeemedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['redeemedAt'] as num).toInt(),
      ),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
        (map['expiresAt'] as num).toInt(),
      ),
      isUsed: (map['isUsed'] as bool?) ?? false,
    );
  }
}

/// Hasil aksi penukaran voucher.
class RedeemResult {
  final bool success;
  final String message;
  final RedeemedVoucher? redeemedVoucher;

  const RedeemResult({
    required this.success,
    required this.message,
    this.redeemedVoucher,
  });
}