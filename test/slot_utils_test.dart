import 'package:barber_shop_booking/core/utils/slot_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseTimeToMinutes / formatMinutesToTime', () {
    test('đổi giờ hợp lệ sang phút', () {
      expect(parseTimeToMinutes('00:00'), 0);
      expect(parseTimeToMinutes('09:00'), 540);
      expect(parseTimeToMinutes('09:30'), 570);
      expect(parseTimeToMinutes('19:00'), 1140);
      expect(parseTimeToMinutes('23:59'), 1439);
    });

    test('giờ sai định dạng ném FormatException', () {
      expect(() => parseTimeToMinutes('9h'), throwsFormatException);
      expect(() => parseTimeToMinutes('24:00'), throwsFormatException);
      expect(() => parseTimeToMinutes('09:60'), throwsFormatException);
      expect(() => parseTimeToMinutes(''), throwsFormatException);
    });

    test('đổi phút sang HH:mm', () {
      expect(formatMinutesToTime(0), '00:00');
      expect(formatMinutesToTime(540), '09:00');
      expect(formatMinutesToTime(570), '09:30');
      expect(formatMinutesToTime(1140), '19:00');
    });
  });

  group('generateTimeSlots', () {
    test('mặc định 09:00 - 19:00 bước 30 phút, không gồm 19:00', () {
      final slots = generateTimeSlots();
      expect(slots.length, 20);
      expect(slots.first, '09:00');
      expect(slots[1], '09:30');
      expect(slots.last, '18:30');
      expect(slots.contains('19:00'), isFalse);
      expect(slots.contains('12:00'), isTrue);
    });

    test('mọi ô cách nhau đúng 30 phút', () {
      final slots = generateTimeSlots();
      for (var i = 1; i < slots.length; i++) {
        expect(
          parseTimeToMinutes(slots[i]) - parseTimeToMinutes(slots[i - 1]),
          30,
        );
      }
    });

    test('hỗ trợ giờ mở/đóng và bước tùy chỉnh', () {
      expect(
        generateTimeSlots(
            openTime: '08:00', closeTime: '10:00', stepMinutes: 60),
        ['08:00', '09:00'],
      );
      expect(
        generateTimeSlots(
                openTime: '09:00', closeTime: '19:00', stepMinutes: 30)
            .length,
        20,
      );
    });

    test('giờ mở >= giờ đóng trả về rỗng', () {
      expect(generateTimeSlots(openTime: '19:00', closeTime: '09:00'), isEmpty);
      expect(generateTimeSlots(openTime: '09:00', closeTime: '09:00'), isEmpty);
    });

    test('bước <= 0 ném ArgumentError', () {
      expect(
        () => generateTimeSlots(stepMinutes: 0),
        throwsArgumentError,
      );
    });
  });

  group('requiredSlotCount / occupiedStartTimes / calculateEndTime', () {
    test('số ô liên tiếp làm tròn lên theo bước 30 phút', () {
      expect(requiredSlotCount(0), 0);
      expect(requiredSlotCount(-15), 0);
      expect(requiredSlotCount(30), 1);
      expect(requiredSlotCount(31), 2);
      expect(requiredSlotCount(45), 2);
      expect(requiredSlotCount(65), 3);
      expect(requiredSlotCount(90), 3);
    });

    test('các ô cần khóa liên tiếp', () {
      expect(occupiedStartTimes('09:00', 45), ['09:00', '09:30']);
      expect(
        occupiedStartTimes('13:00', 90),
        ['13:00', '13:30', '14:00'],
      );
      expect(occupiedStartTimes('09:00', 0), isEmpty);
    });

    test('giờ kết thúc dự kiến', () {
      expect(calculateEndTime('09:00', 45), '09:45');
      expect(calculateEndTime('09:00', 90), '10:30');
      expect(calculateEndTime('18:30', 30), '19:00');
      expect(calculateEndTime('18:00', 90), '19:30');
    });
  });

  group('isSlotPast', () {
    final now = DateTime(2026, 12, 27, 10, 0);

    test('ngày trước hôm nay luôn đã qua', () {
      expect(
        isSlotPast(date: DateTime(2026, 12, 26), time: '18:30', now: now),
        isTrue,
      );
    });

    test('ngày sau hôm nay chưa qua', () {
      expect(
        isSlotPast(date: DateTime(2026, 12, 28), time: '09:00', now: now),
        isFalse,
      );
    });

    test('hôm nay: ô trước hoặc đúng giờ hiện tại là đã qua', () {
      expect(
        isSlotPast(date: DateTime(2026, 12, 27), time: '09:30', now: now),
        isTrue,
      );
      expect(
        isSlotPast(date: DateTime(2026, 12, 27), time: '10:00', now: now),
        isTrue,
      );
      expect(
        isSlotPast(date: DateTime(2026, 12, 27), time: '10:30', now: now),
        isFalse,
      );
    });
  });

  group('exceedsClosingTime', () {
    test('vượt giờ đóng cửa 19:00', () {
      expect(
        exceedsClosingTime(startTime: '18:30', durationMinutes: 30),
        isFalse,
      );
      expect(
        exceedsClosingTime(startTime: '18:30', durationMinutes: 45),
        isTrue,
      );
      expect(
        exceedsClosingTime(startTime: '18:00', durationMinutes: 60),
        isFalse,
      );
      expect(
        exceedsClosingTime(startTime: '18:00', durationMinutes: 65),
        isTrue,
      );
    });

    test('hỗ trợ giờ đóng cửa tùy chỉnh', () {
      expect(
        exceedsClosingTime(
          startTime: '17:30',
          durationMinutes: 60,
          closeTime: '18:00',
        ),
        isTrue,
      );
    });
  });

  group('checkSlotAvailability / isSlotAvailable', () {
    final tomorrow = DateTime(2026, 12, 28);
    final now = DateTime(2026, 12, 27, 10, 0);

    test('ô trống đủ thời lượng thì khả dụng', () {
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 45,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.available,
      );
      expect(
        isSlotAvailable(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 45,
          busyTimes: const {},
          now: now,
        ),
        isTrue,
      );
    });

    test('ô bận (held/booked) bị khóa', () {
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 30,
          busyTimes: const {'09:00'},
          now: now,
        ),
        SlotAvailability.busy,
      );
    });

    test('ô liên tiếp bị bận thì ô bắt đầu bị khóa', () {
      // Cần 2 ô (45 phút): 09:00 + 09:30; 09:30 đã bận -> khóa 09:00
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 45,
          busyTimes: const {'09:30'},
          now: now,
        ),
        SlotAvailability.busy,
      );
      // Với 30 phút chỉ cần ô 09:00 -> vẫn khả dụng
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 30,
          busyTimes: const {'09:30'},
          now: now,
        ),
        SlotAvailability.available,
      );
    });

    test('không đủ thời lượng trước giờ đóng cửa', () {
      expect(
        checkSlotAvailability(
          time: '18:30',
          date: tomorrow,
          durationMinutes: 45,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.exceedsClosing,
      );
      expect(
        checkSlotAvailability(
          time: '18:00',
          date: tomorrow,
          durationMinutes: 60,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.available,
      );
    });

    test('ô đã qua trong hôm nay bị khóa', () {
      expect(
        checkSlotAvailability(
          time: '09:30',
          date: DateTime(2026, 12, 27),
          durationMinutes: 30,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.past,
      );
      // Cần 60 phút từ 10:30: các ô 10:30, 11:00 đều chưa qua
      expect(
        checkSlotAvailability(
          time: '10:30',
          date: DateTime(2026, 12, 27),
          durationMinutes: 60,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.available,
      );
    });

    test('ô không nằm trong lưới -> insufficientConsecutive', () {
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 65,
          busyTimes: const {},
          closeTime: '11:00',
          now: now,
          grid: const ['09:00', '09:30'],
        ),
        SlotAvailability.insufficientConsecutive,
      );
    });

    test('chưa chọn dịch vụ (0 phút) vẫn kiểm tra bận/quá giờ', () {
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 0,
          busyTimes: const {},
          now: now,
        ),
        SlotAvailability.available,
      );
      expect(
        checkSlotAvailability(
          time: '09:00',
          date: tomorrow,
          durationMinutes: 0,
          busyTimes: const {'09:00'},
          now: now,
        ),
        SlotAvailability.busy,
      );
    });
  });

  group('buildSlotId', () {
    test('đúng chuẩn date_HHmm_barberId', () {
      expect(
        buildSlotId(
          date: '2026-12-29',
          time: '09:30',
          barberId: 'barber-nam',
        ),
        '2026-12-29_0930_barber-nam',
      );
      expect(
        buildSlotId(
          date: '2026-12-29',
          time: '09:00',
          barberId: 'barber-huy',
        ),
        '2026-12-29_0900_barber-huy',
      );
    });
  });
}
