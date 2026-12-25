import 'package:flutter/material.dart';

import '../domain/voucher.dart';

/// Daftar katalog voucher yang dapat ditukar dengan poin.
const List<Voucher> kVoucherCatalog = [
  Voucher(
    id: 'voucher_minimarket_5k',
    title: 'Voucher Belanja Rp5.000',
    partner: 'Minimarket Mitra',
    description:
        'Potongan belanja Rp5.000 tanpa minimum transaksi di gerai minimarket mitra.',
    pointsCost: 250,
    category: 'Belanja',
    validityDays: 30,
    accentColor: Color(0xFF0284C7),
    icon: Icons.shopping_bag_outlined,
  ),
  Voucher(
    id: 'voucher_tree_donation',
    title: 'Donasi 1 Bibit Pohon',
    partner: 'Gerakan Hijau Nusantara',
    description:
        'Tukarkan poinmu untuk menanam 1 bibit pohon mangrove atas namamu.',
    pointsCost: 400,
    category: 'Donasi Hijau',
    validityDays: 60,
    accentColor: Color(0xFF059669),
    icon: Icons.park_outlined,
  ),
  Voucher(
    id: 'voucher_ewallet_10k',
    title: 'Saldo E-Wallet Rp10.000',
    partner: 'Dompet Digital',
    description:
        'Klaim kode voucher saldo e-wallet senilai Rp10.000 langsung ke akunmu.',
    pointsCost: 500,
    category: 'E-Wallet',
    validityDays: 30,
    accentColor: Color(0xFF7C3AED),
    icon: Icons.account_balance_wallet_outlined,
  ),
  Voucher(
    id: 'voucher_eco_tumbler',
    title: 'Diskon 25% Produk Ramah Lingkungan',
    partner: 'EcoStore Indonesia',
    description:
        'Berlaku untuk pembelian tumbler, tas belanja lipat, dan sedotan stainless.',
    pointsCost: 600,
    category: 'Eco Product',
    validityDays: 45,
    accentColor: Color(0xFF0F766E),
    icon: Icons.eco_outlined,
  ),
  Voucher(
    id: 'voucher_coffee_15k',
    title: 'Diskon Kopi Rp15.000 (Bawa Tumbler)',
    partner: 'Kedai Kopi Mitra',
    description:
        'Potongan Rp15.000 untuk semua minuman saat membawa tumbler pribadi.',
    pointsCost: 750,
    category: 'Kuliner',
    validityDays: 30,
    accentColor: Color(0xFFD97706),
    icon: Icons.local_cafe_outlined,
  ),
  Voucher(
    id: 'voucher_ewallet_25k',
    title: 'Saldo E-Wallet Rp25.000',
    partner: 'Dompet Digital',
    description:
        'Tukarkan poin terkumpul menjadi saldo e-wallet senilai Rp25.000.',
    pointsCost: 1500,
    category: 'E-Wallet',
    validityDays: 30,
    accentColor: Color(0xFFDB2777),
    icon: Icons.card_giftcard_outlined,
  ),
];