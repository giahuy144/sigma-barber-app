import 'package:flutter_test/flutter_test.dart';

import 'package:barber_shop_booking/core/utils/slot_utils.dart';
import 'package:barber_shop_booking/data/models/slot_model.dart';

void main() {
  test('generates flexible 15-minute starts from opening until closing', () {
    expect(
      generateTimeSlots(openTime: '10:00', closeTime: '10:45'),
      ['10:00', '10:15', '10:30'],
    );
    expect(slotId('2026-12-25', '10:15', 'b01'), '2026-12-25_1015_b01');
  });

  test('reserves consecutive 15-minute blocks for each service duration', () {
    expect(
      requiredSlotIds(
        date: '2026-12-25',
        startTime: '10:15',
        barberId: 'b01',
        durationMinutes: 45,
      ),
      [
        '2026-12-25_1015_b01',
        '2026-12-25_1030_b01',
        '2026-12-25_1045_b01',
      ],
    );
    expect(
      requiredSlotIds(
        date: '2026-12-25',
        startTime: '10:15',
        barberId: 'b01',
        durationMinutes: 50,
      ),
      [
        '2026-12-25_1015_b01',
        '2026-12-25_1030_b01',
        '2026-12-25_1045_b01',
        '2026-12-25_1100_b01',
      ],
    );
  });

  test('does not create appointments that exceed closing time', () {
    expect(
      requiredSlotIds(
        date: '2026-12-25',
        startTime: '18:15',
        barberId: 'b01',
        durationMinutes: 60,
      ),
      isEmpty,
    );
    expect(
      requiredSlotIds(
        date: '2026-12-25',
        startTime: '18:00',
        barberId: 'b01',
        durationMinutes: 60,
      ),
      [
        '2026-12-25_1800_b01',
        '2026-12-25_1815_b01',
        '2026-12-25_1830_b01',
        '2026-12-25_1845_b01',
      ],
    );
  });

  test('requires each consecutive block to be free and 60 minutes ahead', () {
    final now = DateTime(2026, 12, 23, 8, 1);
    expect(
      canStartAt(
        date: '2026-12-23',
        startTime: '10:15',
        barberId: 'b01',
        durationMinutes: 90,
        busySlotIds: const {'2026-12-23_1045_b01'},
        now: now,
      ),
      isFalse,
    );
    expect(
      canStartAt(
        date: '2026-12-23',
        startTime: '09:00',
        barberId: 'b01',
        durationMinutes: 60,
        busySlotIds: const {},
        now: now,
      ),
      isFalse,
    );
    expect(
      canStartAt(
        date: '2026-12-23',
        startTime: '10:15',
        barberId: 'b01',
        durationMinutes: 90,
        busySlotIds: const {},
        now: now,
      ),
      isTrue,
    );
  });

  test('rejects starts that do not align to the slot grid', () {
    expect(
      requiredSlotIds(
        date: '2026-12-25',
        startTime: '09:10',
        barberId: 'b01',
        durationMinutes: 45,
      ),
      isEmpty,
    );
  });

  test('treats malformed or unknown slot records as busy', () {
    const heldWithoutExpiry = SlotModel(
      id: 'slot',
      date: '2026-12-25',
      timeSlot: '10:00',
      barberId: 'b01',
      appointmentId: 'a1',
      userId: 'u1',
      status: 'held',
    );
    const unknownState = SlotModel(
      id: 'slot2',
      date: '2026-12-25',
      timeSlot: '11:00',
      barberId: 'b01',
      appointmentId: 'a2',
      userId: 'u1',
      status: 'unknown',
    );

    expect(heldWithoutExpiry.isBusy, isTrue);
    expect(unknownState.isBusy, isTrue);
  });
}
