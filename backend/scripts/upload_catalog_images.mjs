import fs from 'node:fs';
import path from 'node:path';
import dotenv from 'dotenv';
import { v2 as cloudinary } from 'cloudinary';

dotenv.config({ path: path.resolve('backend/.env') });

const args = process.argv.slice(2);
const targetArg = args.find(a => a.startsWith('--target='))?.split('=')[1];

const hasCloudinary = Boolean(
  process.env.CLOUDINARY_URL ||
  (process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY && process.env.CLOUDINARY_API_SECRET)
);
const hasSupabase = Boolean(process.env.SUPABASE_URL && process.env.SUPABASE_SERVICE_ROLE_KEY);

const target = targetArg || (hasCloudinary ? 'cloudinary' : hasSupabase ? 'supabase' : null);

if (!target) {
  console.error('ERROR: Neither CLOUDINARY_* nor SUPABASE_* credentials found in backend/.env.');
  process.exit(1);
}
if (target === 'cloudinary' && !hasCloudinary) {
  console.error('ERROR: --target=cloudinary requested, but CLOUDINARY_URL / CLOUDINARY_CLOUD_NAME+API_KEY+API_SECRET are missing from backend/.env.');
  process.exit(1);
}

console.log(`Uploading QuickFix catalog assets using target: ${target.toUpperCase()}`);

if (hasCloudinary) {
  if (process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY && process.env.CLOUDINARY_API_SECRET) {
    cloudinary.config({
      cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
      api_key: process.env.CLOUDINARY_API_KEY,
      api_secret: process.env.CLOUDINARY_API_SECRET,
      secure: true,
    });
  } else {
    cloudinary.config({ secure: true });
  }
}

const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const BUCKET = 'catalog-assets';

async function ensureSupabaseBucket() {
  const res = await fetch(`${SUPABASE_URL}/storage/v1/bucket`, {
    headers: { Authorization: `Bearer ${SUPABASE_KEY}`, apikey: SUPABASE_KEY },
  });
  const list = await res.json();
  if (Array.isArray(list) && list.some(b => b.name === BUCKET)) return;
  const createRes = await fetch(`${SUPABASE_URL}/storage/v1/bucket`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${SUPABASE_KEY}`,
      apikey: SUPABASE_KEY,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ id: BUCKET, name: BUCKET, public: true }),
  });
  if (!createRes.ok) {
    throw new Error(`Failed creating Supabase bucket ${BUCKET}: ${await createRes.text()}`);
  }
  console.log(`Created public Supabase bucket: ${BUCKET}`);
}

async function uploadToSupabase(localPath, objectPath, contentType) {
  const buf = fs.readFileSync(localPath);
  const url = `${SUPABASE_URL}/storage/v1/object/${BUCKET}/${objectPath}`;
  for (let attempt = 1; attempt <= 4; attempt++) {
    const res = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${SUPABASE_KEY}`,
        apikey: SUPABASE_KEY,
        'Content-Type': contentType,
        'x-upsert': 'true',
        'cache-control': '31536000',
      },
      body: buf,
    });
    if (res.ok) {
      return `${SUPABASE_URL}/storage/v1/object/public/${BUCKET}/${objectPath}`;
    }
    if (res.status >= 500 || res.status === 429) {
      await new Promise(r => setTimeout(r, attempt * 800));
      continue;
    }
    throw new Error(`Supabase upload failed (${res.status}) for ${objectPath}: ${await res.text()}`);
  }
  throw new Error(`Supabase upload exhausted retries for ${objectPath}`);
}

async function uploadToCloudinary(localPath, folder, publicId, overwrite = false) {
  for (let attempt = 1; attempt <= 4; attempt++) {
    try {
      const res = await cloudinary.uploader.upload(localPath, {
        folder,
        public_id: publicId,
        overwrite,
        invalidate: overwrite,
        resource_type: 'image',
      });
      return cloudinary.url(res.public_id, {
        secure: true,
        fetch_format: 'auto',
        quality: 'auto',
        width: 240,
        height: 240,
        crop: 'fit',
      });
    } catch (e) {
      if (attempt === 4) throw e;
      await new Promise(r => setTimeout(r, attempt * 1000));
    }
  }
}

if (target === 'supabase') {
  await ensureSupabaseBucket();
}

// 1. Upload brand logos
const brandSlugs = [
  'apple', 'samsung', 'xiaomi', 'redmi', 'poco', 'vivo', 'iqoo',
  'oppo', 'realme', 'oneplus', 'motorola', 'nothing', 'pixel',
  'infinix', 'tecno', 'lava', 'honor', 'nokia', 'asus', 'huawei', 'other',
];

const brandLogos = {};
for (const slug of brandSlugs) {
  const logoPath = path.join('assets/brands', `${slug}.png`);
  if (!fs.existsSync(logoPath)) continue;
  brandLogos[slug] = target === 'cloudinary'
    ? await uploadToCloudinary(logoPath, 'quickfix/brands', slug, true)
    : await uploadToSupabase(logoPath, `brands/${slug}.png`, 'image/png');
}
fs.writeFileSync('backend/prisma/catalog-brands.json', JSON.stringify(brandLogos, null, 2));
console.log(`Uploaded ${Object.keys(brandLogos).length} brand logos.`);
if (args.includes('--brands-only')) {
  process.exit(0);
}

// 2. Upload verified phone model photos
const catalogPath = 'backend/prisma/catalog-india.json';
const catalog = JSON.parse(fs.readFileSync(catalogPath, 'utf8'));
let idx = 0;
let uploaded = 0;
let skipped = 0;
const CONCURRENCY = 12;

async function worker() {
  while (true) {
    const i = idx++;
    if (i >= catalog.length) return;
    const item = catalog[i];
    if (!item.localFile || !fs.existsSync(item.localFile)) {
      skipped++;
      continue;
    }
    if (target === 'cloudinary' && item.imageUrl?.includes('res.cloudinary.com')) {
      uploaded++;
      continue;
    }
    if (target === 'supabase' && item.imageUrl?.includes(`${SUPABASE_URL}/storage/v1/object/public/${BUCKET}`)) {
      uploaded++;
      continue;
    }

    item.imageUrl = target === 'cloudinary'
      ? await uploadToCloudinary(item.localFile, `quickfix/models/${item.brandSlug}`, item.slug)
      : await uploadToSupabase(item.localFile, `models/${item.brandSlug}/${item.slug}.jpg`, 'image/jpeg');

    uploaded++;
    if (uploaded % 100 === 0) {
      fs.writeFileSync(catalogPath, JSON.stringify(catalog, null, 2));
      console.log(`Progress: ${uploaded}/${catalog.length}`);
    }
  }
}

await Promise.all(Array.from({ length: CONCURRENCY }, () => worker()));
fs.writeFileSync(catalogPath, JSON.stringify(catalog, null, 2));
console.log(`COMPLETE: uploaded=${uploaded}, skipped=${skipped}, total=${catalog.length}`);
