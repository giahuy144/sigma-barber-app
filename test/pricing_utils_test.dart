import 'package:barber_shop_booking/core/utils/pricing_utils.dart';
import 'package:barber_shop_booking/data/models/service_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('calculateDeposit30', () {
    test('tính 30% và làm tròn tới 1.000đ', () {
      expect(calculateDeposit30(180000), 54000);
      expect(calculateDeposit30(290000), 87000);
      expect(calculateDeposit30(150000), 45000);
      expect(calculateDeposit30(420000), 126000);
    });

    test('làm tròn đúng khi lẻ 500đ', () {
      // 155.000 * 30% = 46.500 -> làm tròn lên 47.000
      expect(calculateDeposit30(155000), 47000);
      // 141.000 * 30% = 42.300 -> 42.000
      expect(calculateDeposit30(141000), 42000);
    });

    test('giá trị 0 hoặc âm trả về 0', () {
      expect(calculateDeposit30(0), 0);
      expect(calculateDeposit30(-100000), 0);
    });
  });

  group('calculatePricingFromLines', () {
    const lines = [
      PricingLine(price: 180000, durationMinutes: 45),
      PricingLine(price: 290000, durationMinutes: 65),
    ];

    test('thanh toán toàn bộ 100%', () {
      final result = calculatePricingFromLines(
        lines,
        paymentOption: kPaymentOptionFull,
      );
      expect(result.totalPrice, 470000);
      expect(result.totalDurationMinutes, 110);
      expect(result.depositAmount, 141000);
      expect(result.paidAmount, 470000);
      expect(result.remainingAmount, 0);
      expect(result.paymentOption, kPaymentOptionFull);
    });

    test('đặt cọc 30% và còn lại thu tại tiệm', () {
      final result = calculatePricingFromLines(
        lines,
        paymentOption: kPaymentOptionDeposit30,
      );
      expect(result.totalPrice, 470000);
      expect(result.totalDurationMinutes, 110);
      expect(result.depositAmount, 141000);
      expect(result.paidAmount, 141000);
      expect(result.remainingAmount, 329000);
      expect(result.paymentOption, kPaymentOptionDeposit30);
      expect(result.paidAmount + result.remainingAmount, result.totalPrice);
    });

    test('đơn rỗng trả về tất cả bằng 0', () {
      final full = calculatePricingFromLines(
        const [],
        paymentOption: kPaymentOptionFull,
      );
      expect(full.totalPrice, 0);
      expect(full.totalDurationMinutes, 0);
      expect(full.paidAmount, 0);
      expect(full.remainingAmount, 0);

      final deposit = calculatePricingFromLines(
        const [],
        paymentOption: kPaymentOptionDeposit30,
      );
      expect(deposit.depositAmount, 0);
      expect(deposit.paidAmount, 0);
      expect(deposit.remainingAmount, 0);
    });

    test('phương án thanh toán không hợp lệ ném ArgumentError', () {
      expect(
        () => calculatePricingFromLines(lines, paymentOption: 'at_salon'),
        throwsArgumentError,
      );
    });
  });

  group('calculatePricing (ServiceModel)', () {
    const services = [
      ServiceModel(
        id: 'svc-cut',
        name: 'Cắt tóc nam',
        price: 180000,
        durationMinutes: 45,
      ),
      ServiceModel(
        id: 'svc-wash',
        name: 'Gội đầu dưỡng sinh',
        price: 140000,
        durationMinutes: 30,
      ),
    ];

    test('cọc 30% của 320.000đ là 96.000đ, còn lại 224.000đ', () {
      final result = calculatePricing(
        services,
        paymentOption: kPaymentOptionDeposit30,
      );
      expect(result.totalPrice, 320000);
      expect(result.totalDurationMinutes, 75);
      expect(result.depositAmount, 96000);
      expect(result.paidAmount, 96000);
      expect(result.remainingAmount, 224000);
    });

    test('toàn bộ 100% của 320.000đ', () {
      final result = calculatePricing(
        services,
        paymentOption: kPaymentOptionFull,
      );
      expect(result.paidAmount, 320000);
      expect(result.remainingAmount, 0);
    });
  });

  test('PricingBreakdown hỗ trợ so sánh giá trị', () {
    const a = PricingBreakdown(
      totalPrice: 100000,
      totalDurationMinutes: 30,
      depositAmount: 30000,
      paidAmount: 100000,
      remainingAmount: 0,
      paymentOption: kPaymentOptionFull,
    );
    const b = PricingBreakdown(
      totalPrice: 100000,
      totalDurationMinutes: 30,
      depositAmount: 30000,
      paidAmount: 100000,
      remainingAmount: 0,
      paymentOption: kPaymentOptionFull,
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });
}
