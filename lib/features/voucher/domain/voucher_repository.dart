import 'voucher.dart';

/// Kontrak repository voucher.
abstract class VoucherRepository {
  Future<List<RedeemedVoucher>> getRedeemedVouchers();
  Future<void> saveRedeemedVoucher(RedeemedVoucher voucher);
  Future<void> markAsUsed(String redeemedId);
}