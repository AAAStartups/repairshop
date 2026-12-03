import "dotenv/config";
import fs from "node:fs";
import path from "node:path";
import { PrismaClient } from "@prisma/client";

const prisma = new PrismaClient();

type PriceTier =
  | "budget"
  | "midrange"
  | "upper_mid"
  | "flagship"
  | "foldable"
  | "iphone_classic"
  | "iphone_modern"
  | "iphone_pro";

interface CatalogModelEntry {
  brandSlug: string;
  name: string;
  slug: string;
  series: string;
  releaseYear: number;
  priceTier?: PriceTier;
  imageUrl?: string;
  sourceImageUrl?: string;
}

const TIER_PRICES: Record<
  PriceTier,
  { screen: number; battery: number; charging: number; camera: number; backGlass: number; water: number; board: number }
> = {
  budget: { screen: 2199, battery: 1199, charging: 799, camera: 1499, backGlass: 899, water: 1299, board: 1999 },
  midrange: { screen: 3299, battery: 1599, charging: 999, camera: 1999, backGlass: 1199, water: 1599, board: 2499 },
  upper_mid: { screen: 4499, battery: 1899, charging: 1199, camera: 2499, backGlass: 1499, water: 1799, board: 2899 },
  flagship: { screen: 6899, battery: 2299, charging: 1499, camera: 3499, backGlass: 1999, water: 2199, board: 3699 },
  foldable: { screen: 14999, battery: 2999, charging: 1899, camera: 4499, backGlass: 2999, water: 2799, board: 4999 },
  iphone_classic: { screen: 3999, battery: 1999, charging: 1499, camera: 2999, backGlass: 1899, water: 1999, board: 3299 },
  iphone_modern: { screen: 6499, battery: 2699, charging: 1799, camera: 3999, backGlass: 2499, water: 2499, board: 4299 },
  iphone_pro: { screen: 9499, battery: 3199, charging: 1999, camera: 5499, backGlass: 2999, water: 2799, board: 4999 },
};

function buildRepairsForModel(modelId: string, tier: PriceTier = "midrange") {
  const p = TIER_PRICES[tier] || TIER_PRICES.midrange;
  return [
    {
      modelId,
      title: "OEM Original Display & Digitizer Replacement",
      category: "SCREEN",
      description:
        "Brand-grade AMOLED/OLED/Retina replacement panel with TrueTone/refresh-rate calibration and factory seal.",
      price: p.screen,
      turnaroundMinutes: 120,
      warrantyDays: 180,
      badge: "OEM Certified",
      isPopular: true,
    },
    {
      modelId,
      title: "High-Capacity Li-Ion Battery Replacement",
      category: "BATTERY",
      description:
        "Fresh 0-cycle OEM battery cell with temperature protection sensor and 500+ charge cycles.",
      price: p.battery,
      turnaroundMinutes: 90,
      warrantyDays: 180,
      badge: "Fast Fix",
      isPopular: true,
    },
    {
      modelId,
      title: "Charging Port & Sub-Board Restoration",
      category: "CHARGING",
      description:
        "Sub-board / port replacement with original fast charging IC and integrated primary microphone.",
      price: p.charging,
      turnaroundMinutes: 60,
      warrantyDays: 90,
      badge: null,
      isPopular: false,
    },
    {
      modelId,
      title: "Rear Camera Module & OIS Calibration",
      category: "CAMERA",
      description:
        "Complete camera sensor module replacement with autofocus and optical image stabilization calibration.",
      price: p.camera,
      turnaroundMinutes: 120,
      warrantyDays: 90,
      badge: null,
      isPopular: false,
    },
    {
      modelId,
      title: "Factory Rear Glass Back Cover",
      category: "BACK_GLASS",
      description:
        "Precision laser back panel removal and factory adhesive seal replacement with camera ring.",
      price: p.backGlass,
      turnaroundMinutes: 90,
      warrantyDays: 90,
      badge: null,
      isPopular: false,
    },
    {
      modelId,
      title: "Ultrasonic Water Damage Decontamination",
      category: "WATER_DAMAGE",
      description:
        "Full motherboard chemical wash, ultrasonic corrosion removal, short-circuit check, and thermal testing.",
      price: p.water,
      turnaroundMinutes: 240,
      warrantyDays: 60,
      badge: "Lab Intensive",
      isPopular: false,
    },
    {
      modelId,
      title: "Motherboard & IC Micro-Soldering Repair",
      category: "MOTHERBOARD",
      description:
        "Chip-level circuit schematic diagnostic, trace reconstruction, and power/audio IC replacement.",
      price: p.board,
      turnaroundMinutes: 240,
      warrantyDays: 90,
      badge: "Expert Lab",
      isPopular: false,
    },
    {
      modelId,
      title: "Comprehensive 32-Point Device Diagnostics",
      category: "DIAGNOSTICS",
      description:
        "Full hardware health check, battery health audit, sensor calibration, and network benchmarks.",
      price: 0.0,
      turnaroundMinutes: 30,
      warrantyDays: 30,
      badge: "Free Diagnostic",
      isPopular: true,
    },
  ];
}

async function main() {
  console.log("Seeding QuickFix India smartphone catalog & repairs...");

  // 1. Default Demo Customer & Technician
  const demoUser = await prisma.user.upsert({
    where: { phoneNumber: "+919876543210" },
    update: {},
    create: {
      phoneNumber: "+919876543210",
      fullName: "Arjun Verma",
      email: "arjun.verma@quickfix.care",
      role: "CUSTOMER",
      isVerified: true,
      addresses: {
        create: {
          label: "Home",
          addressLine1: "#402, Green Glen Layout, Bellandur",
          addressLine2: "Near Outer Ring Road",
          city: "Bengaluru",
          state: "Karnataka",
          postalCode: "560103",
          latitude: 12.9279,
          longitude: 77.6749,
          isDefault: true,
        },
      },
    },
  });

  const demoTech = await prisma.technician.upsert({
    where: { phoneNumber: "+919988776655" },
    update: {},
    create: {
      fullName: "Rajesh Kannan",
      phoneNumber: "+919988776655",
      rating: 4.96,
      totalJobs: 412,
      vehicleType: "QuickFix Express EV (KA-03-QF-9081)",
      currentLat: 12.929,
      currentLng: 77.676,
      isActive: true,
    },
  });

  const demoTechUser = await prisma.user.upsert({
    where: { phoneNumber: "+919988776655" },
    update: { role: "TECHNICIAN", isVerified: true },
    create: {
      phoneNumber: "+919988776655",
      fullName: "Rajesh Kannan",
      email: "rajesh.tech@quickfix.care",
      role: "TECHNICIAN",
      isVerified: true,
    },
  });

  const demoAdminUser = await prisma.user.upsert({
    where: { phoneNumber: "+919900112233" },
    update: { role: "ADMIN", isVerified: true },
    create: {
      phoneNumber: "+919900112233",
      fullName: "QuickFix Ops Admin",
      email: "admin@quickfix.care",
      role: "ADMIN",
      isVerified: true,
    },
  });

  await prisma.technician.upsert({
    where: { phoneNumber: "+919535847861" },
    update: { isActive: true },
    create: {
      fullName: "QuickFix Lead Ops",
      phoneNumber: "+919535847861",
      rating: 5.0,
      totalJobs: 0,
      vehicleType: "QuickFix Command Unit",
      isActive: true,
    },
  });

  await prisma.user.upsert({
    where: { phoneNumber: "+919535847861" },
    update: { role: "ADMIN", isVerified: true },
    create: {
      phoneNumber: "+919535847861",
      fullName: "QuickFix Lead Ops",
      email: "ops@quickfix.care",
      role: "ADMIN",
      isVerified: true,
    },
  });
  console.log(`Seeded User: ${demoUser.fullName}, Tech: ${demoTech.fullName} (${demoTechUser.role}), Admin: ${demoAdminUser.fullName}`);

  const brandLogosPath = path.resolve(process.cwd(), "prisma/catalog-brands.json");
  const brandLogos: Record<string, string> = fs.existsSync(brandLogosPath)
    ? JSON.parse(fs.readFileSync(brandLogosPath, "utf8"))
    : {};

  // 2. All Active Smartphone Brands in India
  const brandsData = [
    { name: "Apple", slug: "apple", popularity: 100, country: "USA" },
    { name: "Samsung", slug: "samsung", popularity: 98, country: "South Korea" },
    { name: "Vivo", slug: "vivo", popularity: 94, country: "China" },
    { name: "OnePlus", slug: "oneplus", popularity: 92, country: "China" },
    { name: "Redmi", slug: "redmi", popularity: 90, country: "China" },
    { name: "Xiaomi", slug: "xiaomi", popularity: 88, country: "China" },
    { name: "Oppo", slug: "oppo", popularity: 86, country: "China" },
    { name: "Realme", slug: "realme", popularity: 84, country: "China" },
    { name: "Motorola", slug: "motorola", popularity: 82, country: "USA" },
    { name: "POCO", slug: "poco", popularity: 80, country: "China" },
    { name: "iQOO", slug: "iqoo", popularity: 78, country: "China" },
    { name: "Nothing", slug: "nothing", popularity: 76, country: "UK" },
    { name: "Google Pixel", slug: "pixel", popularity: 74, country: "USA" },
    { name: "Infinix", slug: "infinix", popularity: 68, country: "Hong Kong" },
    { name: "Tecno", slug: "tecno", popularity: 65, country: "China" },
    { name: "Lava", slug: "lava", popularity: 62, country: "India" },
    { name: "Honor", slug: "honor", popularity: 58, country: "China" },
    { name: "Nokia", slug: "nokia", popularity: 54, country: "Finland" },
    { name: "Asus", slug: "asus", popularity: 50, country: "Taiwan" },
  ];

  const brandIdBySlug = new Map<string, string>();
  for (const b of brandsData) {
    const logoUrl = brandLogos[b.slug] || null;
    const brand = await prisma.brand.upsert({
      where: { slug: b.slug },
      update: {
        name: b.name,
        popularity: b.popularity,
        country: b.country,
        isActive: true,
        ...(logoUrl ? { logoUrl } : {}),
      },
      create: {
        ...b,
        logoUrl,
      },
    });
    brandIdBySlug.set(b.slug, brand.id);
  }
  await prisma.brand.updateMany({
    where: { slug: { notIn: [...brandIdBySlug.keys()] } },
    data: { isActive: false },
  });
  console.log(`Upserted ${brandIdBySlug.size} active India brands.`);

  // 3. Upsert Curated Device Models
  const catalogPath = path.resolve(process.cwd(), "prisma/catalog-india.json");
  if (!fs.existsSync(catalogPath)) {
    throw new Error(`Missing catalog file at ${catalogPath}`);
  }
  const models: CatalogModelEntry[] = JSON.parse(fs.readFileSync(catalogPath, "utf8"));

  const upsertedModelMeta: { id: string; tier: PriceTier }[] = [];
  const BATCH_SIZE = 25;

  for (let i = 0; i < models.length; i += BATCH_SIZE) {
    const chunk = models.slice(i, i + BATCH_SIZE);
    const results = await Promise.all(
      chunk.map(async (m) => {
        const brandId = brandIdBySlug.get(m.brandSlug);
        if (!brandId) return null;
        const resolvedImageUrl = m.imageUrl || m.sourceImageUrl || null;
        const record = await prisma.deviceModel.upsert({
          where: { slug: m.slug },
          update: {
            brandId,
            name: m.name,
            series: m.series,
            releaseYear: m.releaseYear,
            isActive: true,
            ...(resolvedImageUrl ? { imageUrl: resolvedImageUrl } : {}),
          },
          create: {
            brandId,
            name: m.name,
            slug: m.slug,
            series: m.series,
            releaseYear: m.releaseYear,
            imageUrl: resolvedImageUrl,
            hasOemParts: true,
            isActive: true,
          },
        });
        return { id: record.id, tier: (m.priceTier || "midrange") as PriceTier };
      })
    );
    for (const r of results) {
      if (r) upsertedModelMeta.push(r);
    }
  }
  console.log(`Upserted ${upsertedModelMeta.length} device models.`);

  // Deactivate legacy seed slugs not in catalog-india.json so duplicates without images never show up
  const catalogSlugs = models.map((m) => m.slug);
  await prisma.deviceModel.updateMany({
    where: { slug: { notIn: catalogSlugs } },
    data: { isActive: false },
  });

  // 4. Bulk-create repair services ONLY for models that do not have repairs yet
  const existingRepairModels = await prisma.repairService.findMany({
    select: { modelId: true },
    distinct: ["modelId"],
  });
  const seededModelIds = new Set(existingRepairModels.map((r) => r.modelId));

  const repairsToInsert: ReturnType<typeof buildRepairsForModel> = [];
  for (const meta of upsertedModelMeta) {
    if (!seededModelIds.has(meta.id)) {
      repairsToInsert.push(...buildRepairsForModel(meta.id, meta.tier));
    }
  }

  for (let i = 0; i < repairsToInsert.length; i += 500) {
    await prisma.repairService.createMany({
      data: repairsToInsert.slice(i, i + 500),
    });
  }
  console.log(`Inserted ${repairsToInsert.length} repair services across new models.`);
  console.log("Seed completed successfully!");
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
