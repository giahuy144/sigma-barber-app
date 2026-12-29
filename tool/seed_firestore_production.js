// Lưu ý: sau khi siết firestore.rules (chỉ Admin được ghi catalog),
// script tạo user thường tạm thời sẽ bị từ chối (403 PERMISSION_DENIED).
// Hãy dùng `node seed/seed.js` (Firebase Admin SDK) để seed Production.
if (process.env.ALLOW_LEGACY_PRODUCTION_SEED !== '1') {
  console.error(
    'Đã khóa script này vì firestore.rules mới yêu cầu quyền Admin. Hãy chạy `node seed/seed.js` thay thế.',
  );
  process.exit(1);
}

const fs = require('fs');
const path = require('path');

const projectId = 'sigma-barbie';
const apiKey = 'AIzaSyC5s-CAnSz4qABa-I22i--OSntH2YtKScY';
const authBase = 'https://identitytoolkit.googleapis.com/v1';
const firestoreBase =
  `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;
const email = `seed-${Date.now()}@sigma-barbie.local`;
const password = 'SigmaSeed123!';

function firestoreValue(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return { arrayValue: { values: value.map(firestoreValue) } };
  }
  if (typeof value === 'object') {
    return {
      mapValue: {
        fields: Object.fromEntries(
          Object.entries(value).map(([key, item]) => [
            key,
            firestoreValue(item),
          ]),
        ),
      },
    };
  }
  return { stringValue: String(value) };
}

async function createTemporaryUser() {
  const response = await fetch(`${authBase}/accounts:signUp?key=${apiKey}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify({
      email,
      password,
      returnSecureToken: true,
    }),
  });
  if (!response.ok) throw new Error(await response.text());
  return response.json();
}

async function deleteTemporaryUser(idToken) {
  await fetch(`${authBase}/accounts:delete?key=${apiKey}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
    body: JSON.stringify({ idToken }),
  });
}

async function writeDocument(collection, id, data, idToken) {
  const fields = Object.fromEntries(
    Object.entries(data).map(([key, value]) => [
      key,
      firestoreValue(value),
    ]),
  );
  const response = await fetch(
    `${firestoreBase}/${collection}/${encodeURIComponent(id)}`,
    {
      method: 'PATCH',
      headers: {
        Authorization: `Bearer ${idToken}`,
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: JSON.stringify({ fields }),
    },
  );
  if (!response.ok) throw new Error(await response.text());
}

async function seed() {
  const auth = await createTemporaryUser();
  const idToken = auth.idToken;

  try {
    const dataDirectory = path.resolve(__dirname, '..', 'assets', 'data');
    const collections = {
      services: 'services.json',
      products: 'products.json',
      hairstyles: 'hairstyles.json',
      barbers: 'barbers.json',
    };

    for (const [collection, filename] of Object.entries(collections)) {
      const items = JSON.parse(
        fs.readFileSync(path.join(dataDirectory, filename), 'utf8'),
      );
      for (const item of items) {
        const { id, ...data } = item;
        await writeDocument(collection, id, data, idToken);
      }
      console.log(`Seeded production ${collection}: ${items.length}`);
    }

    const shop = JSON.parse(
      fs.readFileSync(path.join(dataDirectory, 'shop_info.json'), 'utf8'),
    );
    await writeDocument('shop', 'info', shop, idToken);
    await writeDocument(
      'shop',
      'homeImages',
      { images: ['assets/images/home-hero.avif'] },
      idToken,
    );

    const timeSlots = JSON.parse(
      fs.readFileSync(path.join(dataDirectory, 'time_slots.json'), 'utf8'),
    );
    for (const slot of timeSlots) {
      await writeDocument(
        'timeSlots',
        slot.id,
        { time: slot.time, period: slot.period },
        idToken,
      );
    }
    console.log(`Seeded production timeSlots: ${timeSlots.length}`);
  } finally {
    await deleteTemporaryUser(idToken);
  }

  console.log(`Production seed complete for ${projectId}.`);
}

seed().catch((error) => {
  console.error(error);
  process.exit(1);
});
