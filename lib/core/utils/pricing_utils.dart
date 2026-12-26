import '../constants/app_constants.dart';
import '../../data/models/service_model.dart';

/// Phương án thanh toán: chuyển khoản toàn bộ (100%).
const String kPaymentOptionFull = 'full';

/// Phương án thanh toán: đặt cọc trước 30%, còn lại trả tại tiệm.
const String kPaymentOptionDeposit30 = 'deposit_30';

/// Một dòng giá trị dùng để tính tổng (tách khỏi model để dễ test).
class PricingLine {
  const PricingLine({required this.price, required this.durationMinutes});

  final int price;
  final int durationMinutes;
}

/// Kết quả tính toán tiền & thời lượng của một đơn đặt lịch.
class PricingBreakdown {
  const PricingBreakdown({
    required this.totalPrice,
    required this.totalDurationMinutes,
    required this.depositAmount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.paymentOption,
  });

  /// Tổng giá trị các gói dịch vụ đã chọn.
  final int totalPrice;

  /// Tổng thời lượng (phút) các gói dịch vụ đã chọn.
  final int totalDurationMinutes;

  /// Tiền cọc 30% (luôn tính sẵn để hiển thị/đối chiếu).
  final int depositAmount;

  /// Số tiền khách chuyển khoản trước.
  final int paidAmount;

  /// Số tiền còn lại thu tại tiệm.
  final int remainingAmount;

  /// `'full'` hoặc `'deposit_30'`.
  final String paymentOption;

  @override
  bool operator ==(Object other) =>
      other is PricingBreakdown &&
      other.totalPrice == totalPrice &&
      other.totalDurationMinutes == totalDurationMinutes &&
      other.depositAmount == depositAmount &&
      other.paidAmount == paidAmount &&
      other.remainingAmount == remainingAmount &&
      other.paymentOption == paymentOption;

  @override
  int get hashCode => Object.hash(totalPrice, totalDurationMinutes,
      depositAmount, paidAmount, remainingAmount, paymentOption);

  @override
  String toString() =>
      'PricingBreakdown(totalPrice: $totalPrice, '
      'totalDurationMinutes: $totalDurationMinutes, '
      'depositAmount: $depositAmount, paidAmount: $paidAmount, '
      'remainingAmount: $remainingAmount, paymentOption: $paymentOption)';
}

/// Tổng tiền của danh sách dòng dịch vụ.
int calculateTotalPrice(Iterable<PricingLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.price);

/// Tổng thời lượng (phút) của danh sách dòng dịch vụ.
int calculateTotalDurationMinutes(Iterable<PricingLine> lines) =>
    lines.fold(0, (sum, line) => sum + line.durationMinutes);

/// Tiền cọc 30% làm tròn đến 1.000đ gần nhất.
///
/// Ví dụ: 180.000đ → 54.000đ; 290.000đ → 87.000đ; 150.000đ → 45.000đ.
int calculateDeposit30(int totalPrice) {
  if (totalPrice <= 0) return 0;
  final raw = totalPrice * AppConstants.depositRate;
  return (raw / 1000).round() * 1000;
}

/// Tính đầy đủ tổng tiền, thời lượng, tiền cọc, đã trả và còn lại.
///
/// [paymentOption] chỉ nhận [kPaymentOptionFull] hoặc [kPaymentOptionDeposit30].
PricingBreakdown calculatePricingFromLines(
  Iterable<PricingLine> lines, {
  required String paymentOption,
}) {
  if (paymentOption != kPaymentOptionFull &&
      paymentOption != kPaymentOptionDeposit30) {
    throw ArgumentError.value(
      paymentOption,
      'paymentOption',
      'Chỉ chấp nhận "$kPaymentOptionFull" hoặc "$kPaymentOptionDeposit30"',
    );
  }
  final totalPrice = calculateTotalPrice(lines);
  final totalDuration = calculateTotalDurationMinutes(lines);
  final deposit = calculateDeposit30(totalPrice);
  final paid = paymentOption == kPaymentOptionDeposit30 ? deposit : totalPrice;
  return PricingBreakdown(
    totalPrice: totalPrice,
    totalDurationMinutes: totalDuration,
    depositAmount: deposit,
    paidAmount: paid,
    remainingAmount: totalPrice - paid,
    paymentOption: paymentOption,
  );
}

/// Tính toán từ danh sách [ServiceModel] đã chọn.
PricingBreakdown calculatePricing(
  Iterable<ServiceModel> services, {
  required String paymentOption,
}) =>
    calculatePricingFromLines(
      services.map((service) => PricingLine(
            price: service.price,
            durationMinutes: service.durationMinutes,
          )),
      paymentOption: paymentOption,
    );
