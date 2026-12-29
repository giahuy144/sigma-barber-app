const fs = require('fs');
const path = require('path');

const projectId = 'sigma-barbie';
const firestoreBase =
  `http://127.0.0.1:8081/v1/projects/${projectId}/databases/(default)/documents`;

function firestoreValue(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value)
      ? { integerValue: String(value) }
      : { doubleValue: value };
  }
  if (Array.isArray(value)) {
    return {
      arrayValue: {
        values: value.map((item) => firestoreValue(item)),
      },
    };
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

async function writeDocument(collection, id, data) {
  const fields = Object.fromEntries(
    Object.entries(data).map(([key, value]) => [
      key,
      firestoreValue(value),
    ]),
  );
  // Firestore Emulator chấp nhận "Bearer owner" để bỏ qua Security Rules khi seed.
  const response = await fetch(
    `${firestoreBase}/${collection}/${encodeURIComponent(id)}`,
    {
      method: 'PATCH',
      headers: {
        Authorization: 'Bearer owner',
        'Content-Type': 'application/json; charset=utf-8',
      },
      body: JSON.stringify({ fields }),
    },
  );
  if (!response.ok) throw new Error(await response.text());
}

async function seed() {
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
      await writeDocument(collection, id, data);
    }
    console.log(`Seeded ${collection}: ${items.length}`);
  }

  const shop = JSON.parse(
    fs.readFileSync(path.join(dataDirectory, 'shop_info.json'), 'utf8'),
  );
  await writeDocument('shop', 'info', shop);
  await writeDocument(
    'shop',
    'homeImages',
    {
      images: shop.heroImageUrl
        ? [shop.heroImageUrl]
        : ['assets/images/home-hero.avif'],
    },
  );

  const timeSlots = JSON.parse(
    fs.readFileSync(path.join(dataDirectory, 'time_slots.json'), 'utf8'),
  );
  for (const slot of timeSlots) {
    await writeDocument(
      'timeSlots',
      slot.id,
      { time: slot.time, period: slot.period },
    );
  }
  console.log(`Seeded timeSlots: ${timeSlots.length}`);
  console.log('Firebase Emulator seeding complete.');
}

seed().catch((error) => {
  console.error(error);
  process.exit(1);
});
