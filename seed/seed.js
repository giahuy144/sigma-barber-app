// Nạp dữ liệu mẫu lên Firestore Production bằng Firebase Admin SDK.
// Đọc trực tiếp từ assets/data/*.json để khớp 100% với schema của ứng dụng.
// Chạy: node seed/seed.js (từ thư mục gốc) hoặc node seed.js (trong seed/).
const fs = require('fs');
const path = require('path');
const { initializeApp, cert } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

const serviceAccountPath = path.resolve(__dirname, 'serviceAccountKey.json');
if (!fs.existsSync(serviceAccountPath)) {
  console.error('Không tìm thấy seed/serviceAccountKey.json.');
  process.exit(1);
}

initializeApp({ credential: cert(require(serviceAccountPath)) });
const db = getFirestore();

const dataDir = path.resolve(__dirname, '..', 'assets', 'data');

function readJson(filename) {
  return JSON.parse(fs.readFileSync(path.join(dataDir, filename), 'utf8'));
}

async function seed() {
  const batch = db.batch();

  const collections = {
    services: 'services.json',
    products: 'products.json',
    hairstyles: 'hairstyles.json',
    barbers: 'barbers.json',
  };

  for (const [collection, filename] of Object.entries(collections)) {
    const items = readJson(filename);
    for (const item of items) {
      const { id, ...fields } = item;
      batch.set(db.collection(collection).doc(id), fields, { merge: true });
    }
    console.log(`Queued ${collection}: ${items.length}`);
  }

  const timeSlots = readJson('time_slots.json');
  for (const slot of timeSlots) {
    batch.set(
      db.collection('timeSlots').doc(slot.id),
      { time: slot.time, period: slot.period },
      { merge: true },
    );
  }
  console.log(`Queued timeSlots: ${timeSlots.length}`);

  const shopInfo = readJson('shop_info.json');
  batch.set(db.collection('shop').doc('info'), shopInfo, { merge: true });
  batch.set(
    db.collection('shop').doc('homeImages'),
    {
      images: shopInfo.heroImageUrl
        ? [shopInfo.heroImageUrl]
        : ['assets/images/home-hero.avif'],
    },
    { merge: true },
  );

  await batch.commit();
  console.log('Đã nạp xong dữ liệu mẫu lên Firestore (khớp schema app).');
}

seed().catch((e) => {
  console.error(e);
  process.exit(1);
});
