import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} from 'firebase/firestore';

const PROJECT_ID = 'demo-sigma-barber';
const CUSTOMER_A = 'customer-a';
const CUSTOMER_B = 'customer-b';
const ADMIN = 'admin-1';

const RULES = fs.readFileSync(
  fileURLToPath(new URL('../firestore.rules.proposed', import.meta.url)),
  'utf8',
);

const FIXED_TIME = Timestamp.fromDate(new Date('2026-12-31T00:00:00Z'));
const EXPIRES_AT = Timestamp.fromDate(new Date('2026-12-31T01:00:00Z'));
const SLOT_1000 = 'barber-1_20261231_1000';

let testEnv;

function firestoreHostAndPort() {
  const fromEnv = process.env.FIRESTORE_EMULATOR_HOST;
  if (fromEnv) {
    const [host, port] = fromEnv.split(':');
    return { host, port: Number(port) };
  }
  return { host: '127.0.0.1', port: 8085 };
}

/**
 * Dữ liệu đúng theo AppointmentModel.toMap() trong lib/data/models/appointment_model.dart.
 * Tất cả 34 field luôn có mặt, kể cả các field null/0/'none'.
 */
function appointmentData(overrides = {}) {
  return {
    id: 'appointment-1',
    bookingCode: 'SB123456',
    userId: CUSTOMER_A,
    customerName: 'Khách A',
    customerPhone: '0901234567',
    customerEmail: '',
    barberId: 'barber-1',
    barberName: 'Thợ 1',
    items: [
      {
        serviceId: 'svc-1',
        name: 'Cắt tóc nam',
        price: 180000,
        durationMinutes: 45,
      },
    ],
    totalPrice: 180000,
    totalDurationMinutes: 45,
    paidAmount: 180000,
    remainingAmount: 0,
    date: '2026-12-31',
    timeSlot: '10:00',
    endTime: '10:45',
    slotIds: [SLOT_1000],
    paymentOption: 'full',
    transferNote: '',
    status: 'confirmed',
    quoteBleachPasses: null,
    quoteTotalPrice: null,
    quoteDurationMinutes: null,
    quoteNotes: '',
    customerNote: '',
    refundStatus: 'none',
    cancelReason: null,
    cancelledBy: null,
    refundAmount: 0,
    revenueAmount: 0,
    expiresAt: null,
    checkedInAt: null,
    createdAt: FIXED_TIME,
    updatedAt: FIXED_TIME,
    ...overrides,
  };
}

/** Payload đúng như FirebaseBookingRepository.createHold(). */
function createHoldData(id, overrides = {}) {
  return appointmentData({
    id,
    status: 'awaiting_payment',
    expiresAt: EXPIRES_AT,
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  });
}

/** Payload đúng như FirebaseBookingRepository.createQuoteRequest(). */
function createQuoteRequestData(id, overrides = {}) {
  return appointmentData({
    id,
    bookingCode: 'DLQUOTE1',
    items: [
      {
        serviceId: 'svc-color',
        name: 'Nhuộm tóc',
        price: 0,
        durationMinutes: 0,
      },
    ],
    totalPrice: 0,
    totalDurationMinutes: 0,
    paidAmount: 0,
    remainingAmount: 0,
    date: '2026-12-31',
    timeSlot: '10:00',
    endTime: '10:00',
    slotIds: [],
    paymentOption: 'pay_at_shop',
    status: 'awaiting_quote',
    customerNote: 'Tóc đã nhuộm đen',
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    ...overrides,
  });
}

/** Payload đúng như slot được ghi trong FirebaseBookingRepository. */
function slotData({
  date = '2026-12-31',
  timeSlot = '10:00',
  barberId = 'barber-1',
  appointmentId,
  userId = CUSTOMER_A,
  status = 'held',
  expiresAt = EXPIRES_AT,
}) {
  return {
    date,
    timeSlot,
    barberId,
    appointmentId,
    userId,
    status,
    expiresAt,
  };
}

/** Payload hủy của FirebaseAppointmentRepository.cancelByCustomer(). */
function customerCancelData({
  refundAmount,
  refundStatus,
  revenueAmount,
}) {
  return {
    status: 'cancelled',
    cancelledBy: 'customer',
    refundAmount,
    refundStatus,
    revenueAmount,
    updatedAt: serverTimestamp(),
  };
}

function dbFor(uid) {
  return testEnv.authenticatedContext(uid).firestore();
}

async function seedDocs(entries) {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const [path, data] of entries) {
      await setDoc(doc(db, path), data);
    }
  });
}

async function seedAppointment(id, overrides = {}, slots = []) {
  const data = appointmentData({ id, ...overrides });
  const entries = [[`appointments/${id}`, data]];
  for (const slot of slots) {
    entries.push([`slots/${slot.id}`, slot.data]);
  }
  await seedDocs(entries);
}

before(async () => {
  const { host, port } = firestoreHostAndPort();
  testEnv = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: { host, port, rules: RULES },
  });
});

after(async () => {
  await testEnv.cleanup();
});

beforeEach(async () => {
  await testEnv.clearFirestore();
  await seedDocs([[`admins/${ADMIN}`, { role: 'admin' }]]);
});

// ---------------------------------------------------------------------------
// Nhóm 1: Tạo giữ chỗ và tạo yêu cầu báo giá
// ---------------------------------------------------------------------------
test('[1] Khách tạo appointment awaiting_payment đúng payload createHold → allow', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    setDoc(
      doc(db, 'appointments', 'hold-1'),
      createHoldData('hold-1', { userId: CUSTOMER_A, slotIds: [SLOT_1000] }),
    ),
  );
  await assertSucceeds(
    setDoc(
      doc(db, `slots/${SLOT_1000}`),
      slotData({ appointmentId: 'hold-1' }),
    ),
  );
});

test('[1] Khách tạo yêu cầu báo giá awaiting_quote (slotIds rỗng, 1 item) → allow', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    setDoc(
      doc(db, 'appointments', 'quote-1'),
      createQuoteRequestData('quote-1', { userId: CUSTOMER_A }),
    ),
  );
});

test('[1] awaiting_quote có slotIds không rỗng → deny', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    setDoc(
      doc(db, 'appointments', 'quote-bad-slots'),
      createQuoteRequestData('quote-bad-slots', {
        userId: CUSTOMER_A,
        slotIds: [SLOT_1000],
      }),
    ),
  );
});

test('[1] awaiting_quote có nhiều hơn 1 item → deny', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    setDoc(
      doc(db, 'appointments', 'quote-bad-items'),
      createQuoteRequestData('quote-bad-items', {
        userId: CUSTOMER_A,
        items: [
          {
            serviceId: 'svc-color',
            name: 'Nhuộm tóc',
            price: 0,
            durationMinutes: 0,
          },
          {
            serviceId: 'svc-1',
            name: 'Cắt tóc nam',
            price: 180000,
            durationMinutes: 45,
          },
        ],
      }),
    ),
  );
});

test('[1] Khách tạo appointment cho userId của người khác → deny', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    setDoc(
      doc(db, 'appointments', 'hold-other-user'),
      createHoldData('hold-other-user', { userId: CUSTOMER_B }),
    ),
  );
});

test('[1] Khách tạo appointment awaiting_payment không có slotIds → deny', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    setDoc(
      doc(db, 'appointments', 'hold-no-slots'),
      createHoldData('hold-no-slots', { userId: CUSTOMER_A, slotIds: [] }),
    ),
  );
});

test('[1] Khách tạo appointment ở trạng thái khác awaiting_payment/awaiting_quote → deny', async () => {
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    setDoc(
      doc(db, 'appointments', 'hold-confirmed'),
      createHoldData('hold-confirmed', {
        userId: CUSTOMER_A,
        status: 'confirmed',
      }),
    ),
  );
});

// ---------------------------------------------------------------------------
// Nhóm 2: confirmTransfer
// ---------------------------------------------------------------------------
test('[2] Khách xác nhận chuyển khoản awaiting_payment → pending, chỉ đổi status/updatedAt → allow', async () => {
  await seedAppointment(
    'transfer-1',
    { status: 'awaiting_payment', paidAmount: 180000 },
    [{ id: SLOT_1000, data: slotData({ appointmentId: 'transfer-1' }) }],
  );
  const db = dbFor(CUSTOMER_A);

  await assertSucceeds(
    updateDoc(doc(db, 'appointments', 'transfer-1'), {
      status: 'pending',
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(
    updateDoc(doc(db, `slots/${SLOT_1000}`), {
      status: 'booked',
      expiresAt: null,
    }),
  );

  const snap = await assertSucceeds(
    getDoc(doc(db, 'appointments', 'transfer-1')),
  );
  assert.equal(snap.data().status, 'pending');
  assert.equal(snap.data().revenueAmount, 0);
});

test('[2] confirmTransfer cố sửa totalPrice → deny', async () => {
  await seedAppointment('transfer-tamper-price', { status: 'awaiting_payment' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'transfer-tamper-price'), {
      status: 'pending',
      totalPrice: 170000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[2] Khách cập nhật slot held → booked của mình → allow', async () => {
  await seedAppointment(
    'transfer-slot',
    { status: 'awaiting_payment' },
    [{ id: SLOT_1000, data: slotData({ appointmentId: 'transfer-slot' }) }],
  );
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(doc(db, `slots/${SLOT_1000}`), {
      status: 'booked',
      expiresAt: null,
    }),
  );
});

test('[2] Khách cập nhật slot của người khác → deny', async () => {
  await seedDocs([
    [
      `slots/${SLOT_1000}`,
      slotData({
        appointmentId: 'other-appointment',
        userId: CUSTOMER_B,
        status: 'held',
      }),
    ],
  ]);
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, `slots/${SLOT_1000}`), {
      status: 'booked',
      expiresAt: null,
    }),
  );
});

test('[2] confirmed → pending bị chặn → deny', async () => {
  await seedAppointment('transfer-confirmed', { status: 'confirmed' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'transfer-confirmed'), {
      status: 'pending',
      updatedAt: serverTimestamp(),
    }),
  );
});

// ---------------------------------------------------------------------------
// Nhóm 3: cancelHold và hủy khi awaiting_payment
// ---------------------------------------------------------------------------
test('[3] cancelHold: awaiting_payment → cancelled, chỉ ghi status/cancelledBy/updatedAt → allow', async () => {
  await seedAppointment(
    'cancel-hold-1',
    { status: 'awaiting_payment', paidAmount: 180000 },
    [{ id: SLOT_1000, data: slotData({ appointmentId: 'cancel-hold-1' }) }],
  );
  const db = dbFor(CUSTOMER_A);

  await assertSucceeds(
    updateDoc(doc(db, 'appointments', 'cancel-hold-1'), {
      status: 'cancelled',
      cancelledBy: 'customer',
      updatedAt: serverTimestamp(),
    }),
  );
  await assertSucceeds(deleteDoc(doc(db, `slots/${SLOT_1000}`)));

  const snap = await assertSucceeds(
    getDoc(doc(db, 'appointments', 'cancel-hold-1')),
  );
  assert.equal(snap.data().status, 'cancelled');
  assert.equal(snap.data().cancelledBy, 'customer');
  assert.equal(snap.data().refundAmount, 0);
  assert.equal(snap.data().refundStatus, 'none');
  assert.equal(snap.data().revenueAmount, 0);
});

test('[3] cancelByCustomer trên awaiting_payment ghi rõ 0/none/0 → allow', async () => {
  await seedAppointment('cancel-wait-1', {
    status: 'awaiting_payment',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'cancel-wait-1'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'none',
        revenueAmount: 0,
      }),
    ),
  );
});

test('[3] awaiting_payment hủy nhưng revenueAmount > 0 → deny', async () => {
  await seedAppointment('cancel-wait-revenue', {
    status: 'awaiting_payment',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'cancel-wait-revenue'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'none',
        revenueAmount: 1000,
      }),
    ),
  );
});

test('[3] awaiting_payment hủy nhưng refundStatus khác none → deny', async () => {
  await seedAppointment('cancel-wait-refund-status', {
    status: 'awaiting_payment',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'cancel-wait-refund-status'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'refund_pending',
        revenueAmount: 0,
      }),
    ),
  );
});

test('[3] cancelHold gọi nhầm trên đơn pending đã thanh toán (giữ tiền 0) → deny', async () => {
  await seedAppointment('cancel-hold-pending', {
    status: 'pending',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'cancel-hold-pending'), {
      status: 'cancelled',
      cancelledBy: 'customer',
      updatedAt: serverTimestamp(),
    }),
  );
});

// ---------------------------------------------------------------------------
// Nhóm 4: Hủy miễn phí trước 2 giờ (cancelByCustomer)
// ---------------------------------------------------------------------------
test('[4] Hủy miễn phí đơn confirmed đã trả đủ: hoàn 100%, doanh thu 0, giữ nguyên 6 trường → allow', async () => {
  await seedAppointment(
    'free-confirmed',
    {
      status: 'confirmed',
      totalPrice: 180000,
      paidAmount: 180000,
    },
    [{ id: SLOT_1000, data: slotData({ appointmentId: 'free-confirmed', status: 'booked', expiresAt: null }) }],
  );
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'free-confirmed'),
      customerCancelData({
        refundAmount: 180000,
        refundStatus: 'refund_pending',
        revenueAmount: 0,
      }),
    ),
  );
  await assertSucceeds(deleteDoc(doc(db, `slots/${SLOT_1000}`)));
});

test('[4] Hủy miễn phí đơn pending chưa thanh toán: 0/none/0 → allow', async () => {
  await seedAppointment('free-unpaid', {
    status: 'pending',
    totalPrice: 180000,
    paidAmount: 0,
  });
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'free-unpaid'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'none',
        revenueAmount: 0,
      }),
    ),
  );
});

const immutableTamperCases = [
  ['paidAmount', 179000],
  ['totalPrice', 179000],
  ['date', '2027-01-01'],
  ['timeSlot', '11:00'],
  ['barberId', 'barber-2'],
  ['slotIds', ['barber-1_20261231_1130']],
];

for (const [field, value] of immutableTamperCases) {
  test(`[4] Hủy miễn phí cố sửa ${field} → deny`, async () => {
    const id = `free-tamper-${field}`;
    await seedAppointment(id, {
      status: 'confirmed',
      totalPrice: 180000,
      paidAmount: 180000,
    });
    const db = dbFor(CUSTOMER_A);
    await assertFails(
      updateDoc(doc(db, 'appointments', id), {
        ...customerCancelData({
          refundAmount: 180000,
          refundStatus: 'refund_pending',
          revenueAmount: 0,
        }),
        [field]: value,
      }),
    );
  });
}

// ---------------------------------------------------------------------------
// Nhóm 5: Hủy muộn dưới 2 giờ (cancelByCustomer)
// ---------------------------------------------------------------------------
test('[5] Hủy muộn đơn confirmed trả đủ: giữ 60.000đ (30% của 199.000đ), hoàn 139.000đ → allow', async () => {
  await seedAppointment('late-paid-full', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
    paymentOption: 'full',
    remainingAmount: 0,
  });
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'late-paid-full'),
      customerCancelData({
        refundAmount: 139000,
        refundStatus: 'refund_pending',
        revenueAmount: 60000,
      }),
    ),
  );
});

test('[5] Hủy muộn đơn cọc 30% (54.000đ): giữ 54.000đ, không hoàn → allow', async () => {
  await seedAppointment('late-deposit', {
    status: 'pending',
    totalPrice: 180000,
    paidAmount: 54000,
    paymentOption: 'deposit_30',
    remainingAmount: 126000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'late-deposit'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'none',
        revenueAmount: 54000,
      }),
    ),
  );
});

test('[5] Hủy muộn nhưng refundAmount + revenueAmount != paidAmount → deny', async () => {
  await seedAppointment('late-bad-sum', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'late-bad-sum'),
      customerCancelData({
        refundAmount: 139000,
        refundStatus: 'refund_pending',
        revenueAmount: 59000,
      }),
    ),
  );
});

test('[5] Hủy muộn refundAmount > 0 nhưng refundStatus = none → deny', async () => {
  await seedAppointment('late-bad-status-1', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'late-bad-status-1'),
      customerCancelData({
        refundAmount: 139000,
        refundStatus: 'none',
        revenueAmount: 60000,
      }),
    ),
  );
});

test('[5] Hủy muộn refundAmount = 0 nhưng refundStatus = refund_pending → deny', async () => {
  await seedAppointment('late-bad-status-2', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'late-bad-status-2'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'refund_pending',
        revenueAmount: 199000,
      }),
    ),
  );
});

test('[5] Hủy muộn revenueAmount > paidAmount → deny', async () => {
  await seedAppointment('late-revenue-too-high', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(
      doc(db, 'appointments', 'late-revenue-too-high'),
      customerCancelData({
        refundAmount: 0,
        refundStatus: 'none',
        revenueAmount: 200000,
      }),
    ),
  );
});

test('[5] Rủi ro client tự tính: hủy muộn khai hoàn 100%, doanh thu 0 vẫn được rules cho phép → allow (ghi nhận rủi ro)', async () => {
  await seedAppointment('late-client-zero-revenue', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(
      doc(db, 'appointments', 'late-client-zero-revenue'),
      customerCancelData({
        refundAmount: 199000,
        refundStatus: 'refund_pending',
        revenueAmount: 0,
      }),
    ),
  );
});

// ---------------------------------------------------------------------------
// Nhóm 6: Báo giá nhuộm/tẩy
// ---------------------------------------------------------------------------
test('[6] Admin báo giá quote_offered rồi khách chấp nhận quote_offered → confirmed kèm 4 slot booked → allow', async () => {
  const id = 'dye-1';
  await seedAppointment(id, {
    bookingCode: 'DLQUOTE1',
    items: [
      {
        serviceId: 'svc-color',
        name: 'Nhuộm tóc',
        price: 0,
        durationMinutes: 0,
      },
    ],
    totalPrice: 0,
    totalDurationMinutes: 0,
    paidAmount: 0,
    remainingAmount: 0,
    date: '2026-12-31',
    timeSlot: '10:00',
    endTime: '10:00',
    slotIds: [],
    paymentOption: 'pay_at_shop',
    status: 'awaiting_quote',
    customerNote: 'Tóc đã nhuộm đen',
  });

  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', id), {
      status: 'quote_offered',
      quoteBleachPasses: 2,
      quoteTotalPrice: 950000,
      quoteDurationMinutes: 120,
      quoteNotes: 'Cần kiểm tra nền tóc trực tiếp.',
      updatedAt: serverTimestamp(),
    }),
  );

  const slotIds = ['1000', '1030', '1100', '1130'].map(
    (time) => `barber-1_20261231_${time}`,
  );
  const db = dbFor(CUSTOMER_A);
  await assertSucceeds(
    updateDoc(doc(db, 'appointments', id), {
      status: 'confirmed',
      items: [
        {
          serviceId: 'svc-color',
          name: 'Nhuộm tóc',
          price: 950000,
          durationMinutes: 120,
          bleachPasses: 2,
        },
      ],
      totalPrice: 950000,
      totalDurationMinutes: 120,
      remainingAmount: 950000,
      endTime: '12:00',
      slotIds,
      updatedAt: serverTimestamp(),
    }),
  );
  for (const [index, slotId] of slotIds.entries()) {
    await assertSucceeds(
      setDoc(
        doc(db, `slots/${slotId}`),
        slotData({
          timeSlot: ['10:00', '10:30', '11:00', '11:30'][index],
          appointmentId: id,
          status: 'booked',
          expiresAt: null,
        }),
      ),
    );
  }
});

test('[6] Khách chấp nhận báo giá nhưng totalPrice khác quoteTotalPrice → deny', async () => {
  const id = 'dye-bad-price';
  await seedAppointment(id, {
    status: 'quote_offered',
    quoteBleachPasses: 2,
    quoteTotalPrice: 950000,
    quoteDurationMinutes: 120,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', id), {
      status: 'confirmed',
      items: [],
      totalPrice: 900000,
      totalDurationMinutes: 120,
      remainingAmount: 900000,
      endTime: '12:00',
      slotIds: ['barber-1_20261231_1000'],
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[6] Khách chấp nhận báo giá nhưng remainingAmount không khớp → deny', async () => {
  const id = 'dye-bad-remaining';
  await seedAppointment(id, {
    status: 'quote_offered',
    quoteBleachPasses: 2,
    quoteTotalPrice: 950000,
    quoteDurationMinutes: 120,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', id), {
      status: 'confirmed',
      items: [],
      totalPrice: 950000,
      totalDurationMinutes: 120,
      remainingAmount: 900000,
      endTime: '12:00',
      slotIds: ['barber-1_20261231_1000'],
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[6] quote_offered chưa có dữ liệu báo giá hợp lệ → deny', async () => {
  const id = 'dye-missing-quote';
  await seedAppointment(id, { status: 'quote_offered' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', id), {
      status: 'confirmed',
      items: [],
      totalPrice: 950000,
      totalDurationMinutes: 120,
      remainingAmount: 950000,
      endTime: '12:00',
      slotIds: ['barber-1_20261231_1000'],
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[6] Khách chấp nhận báo giá nhưng sửa date → deny', async () => {
  const id = 'dye-tamper-date';
  await seedAppointment(id, {
    status: 'quote_offered',
    quoteBleachPasses: 2,
    quoteTotalPrice: 950000,
    quoteDurationMinutes: 120,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', id), {
      status: 'confirmed',
      items: [],
      totalPrice: 950000,
      totalDurationMinutes: 120,
      remainingAmount: 950000,
      endTime: '12:00',
      slotIds: ['barber-1_20261231_1000'],
      date: '2027-01-01',
      updatedAt: serverTimestamp(),
    }),
  );
});

// ---------------------------------------------------------------------------
// Nhóm 7: Chặn thao tác sai của khách
// ---------------------------------------------------------------------------
test('[7] Khách chuyển confirmed → completed → deny', async () => {
  await seedAppointment('bad-complete', { status: 'confirmed' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-complete'), {
      status: 'completed',
      revenueAmount: 180000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách chuyển confirmed → no_show → deny', async () => {
  await seedAppointment('bad-noshow', { status: 'confirmed' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-noshow'), {
      status: 'no_show',
      refundAmount: 139000,
      refundStatus: 'refund_pending',
      revenueAmount: 60000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách chuyển cancelled → refundStatus refunded → deny', async () => {
  await seedAppointment('bad-refunded', {
    status: 'cancelled',
    cancelledBy: 'customer',
    refundAmount: 180000,
    refundStatus: 'refund_pending',
    revenueAmount: 0,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-refunded'), {
      refundStatus: 'refunded',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách sửa revenueAmount ngoài nhánh hủy → deny', async () => {
  await seedAppointment('bad-revenue', { status: 'confirmed' });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-revenue'), {
      revenueAmount: 180000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách A đọc/sửa appointment của khách B → deny', async () => {
  await seedAppointment('other-user', { userId: CUSTOMER_B });
  const db = dbFor(CUSTOMER_A);
  await assertFails(getDoc(doc(db, 'appointments', 'other-user')));
  await assertFails(
    updateDoc(doc(db, 'appointments', 'other-user'), {
      status: 'cancelled',
      cancelledBy: 'customer',
      refundAmount: 180000,
      refundStatus: 'refund_pending',
      revenueAmount: 0,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Nhánh hủy cố ghi thêm cancelReason → deny', async () => {
  await seedAppointment('bad-extra-field', {
    status: 'confirmed',
    totalPrice: 180000,
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-extra-field'), {
      ...customerCancelData({
        refundAmount: 180000,
        refundStatus: 'refund_pending',
        revenueAmount: 0,
      }),
      cancelReason: 'Khách tự nhập',
    }),
  );
});

test('[7] Khách hủy nhưng cancelledBy = admin → deny', async () => {
  await seedAppointment('bad-cancelled-by', {
    status: 'awaiting_payment',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-cancelled-by'), {
      status: 'cancelled',
      cancelledBy: 'admin',
      refundAmount: 0,
      refundStatus: 'none',
      revenueAmount: 0,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách cố từ chối đơn pending (hành vi Admin) → deny', async () => {
  await seedAppointment('bad-customer-reject', {
    status: 'pending',
    paidAmount: 180000,
  });
  const db = dbFor(CUSTOMER_A);
  await assertFails(
    updateDoc(doc(db, 'appointments', 'bad-customer-reject'), {
      status: 'cancelled',
      cancelledBy: 'admin',
      cancelReason: 'Không nhận được tiền',
      refundAmount: 0,
      refundStatus: 'none',
      revenueAmount: 0,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[7] Khách chưa đăng nhập đọc appointment → deny', async () => {
  await seedAppointment('private-read', { userId: CUSTOMER_A });
  const db = testEnv.unauthenticatedContext().firestore();
  await assertFails(getDoc(doc(db, 'appointments', 'private-read')));
});

// ---------------------------------------------------------------------------
// Nhóm 8: Admin và lý do từ chối không có tiền tố [shop_fault]
// ---------------------------------------------------------------------------
test('[8] Admin confirm pending → confirmed → allow', async () => {
  await seedAppointment('admin-confirm', { status: 'pending' });
  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', 'admin-confirm'), {
      status: 'confirmed',
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[8] Admin reject lỗi tiệm: lưu cancelReason đã làm sạch, khách đọc không thấy [shop_fault] → allow', async () => {
  await seedAppointment('admin-reject', {
    status: 'pending',
    paidAmount: 180000,
  });
  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', 'admin-reject'), {
      status: 'cancelled',
      cancelledBy: 'admin',
      cancelReason: 'Lỗi từ phía tiệm',
      refundAmount: 180000,
      refundStatus: 'refund_pending',
      revenueAmount: 0,
      updatedAt: serverTimestamp(),
    }),
  );

  const customerDb = dbFor(CUSTOMER_A);
  const snap = await assertSucceeds(
    getDoc(doc(customerDb, 'appointments', 'admin-reject')),
  );
  const data = snap.data();
  assert.equal(data.cancelReason, 'Lỗi từ phía tiệm');
  assert.equal(data.cancelReason.includes('[shop_fault]'), false);
  assert.equal(JSON.stringify(data).includes('[shop_fault]'), false);
  assert.equal(data.refundAmount, 180000);
  assert.equal(data.refundStatus, 'refund_pending');
  assert.equal(data.revenueAmount, 0);
});

test('[8] Admin complete confirmed → completed, revenueAmount = totalPrice → allow', async () => {
  await seedAppointment('admin-complete', {
    status: 'confirmed',
    totalPrice: 180000,
    paidAmount: 54000,
  });
  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', 'admin-complete'), {
      status: 'completed',
      revenueAmount: 180000,
      checkedInAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[8] Admin markNoShow confirmed → no_show kèm tiền giữ lại/hoàn → allow', async () => {
  await seedAppointment('admin-noshow', {
    status: 'confirmed',
    totalPrice: 199000,
    paidAmount: 199000,
  });
  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', 'admin-noshow'), {
      status: 'no_show',
      refundAmount: 139000,
      refundStatus: 'refund_pending',
      revenueAmount: 60000,
      updatedAt: serverTimestamp(),
    }),
  );
});

test('[8] Admin markRefunded cancelled + refund_pending + tiền hoàn > 0 → allow', async () => {
  await seedAppointment('admin-refunded', {
    status: 'cancelled',
    cancelledBy: 'admin',
    cancelReason: 'Lỗi từ phía tiệm',
    refundAmount: 180000,
    refundStatus: 'refund_pending',
    revenueAmount: 0,
  });
  const adminDb = dbFor(ADMIN);
  await assertSucceeds(
    updateDoc(doc(adminDb, 'appointments', 'admin-refunded'), {
      refundStatus: 'refunded',
      updatedAt: serverTimestamp(),
    }),
  );
});
