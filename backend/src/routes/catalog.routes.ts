import { Router, Request, Response } from "express";
import { prisma } from "../db.js";
import { rateLimit } from "../middleware/rateLimit.js";

const MAX_CATALOG_LIMIT = 100;
const MAX_SEARCH_LENGTH = 80;
const searchLimiter = rateLimit({ prefix: "catalog_search_ip", max: 120, windowMs: 10 * 60 * 1000 });

function catalogLimit(req: Request, fallback: number): number {
  return Math.min(MAX_CATALOG_LIMIT, Math.max(1, Number(req.query.limit) || fallback));
}

function handleCatalogError(res: Response, error: unknown, context: string) {
  console.error(`[catalog] ${context} failed`, error);
  return res.status(500).json({ success: false, message: "Something went wrong. Please try again." });
}

export const catalogRouter = Router();

const CATALOG_CACHE_HEADER = "public, max-age=300, s-maxage=3600, stale-while-revalidate=86400";

const CATEGORY_ORDER = [
  "SCREEN",
  "BATTERY",
  "CHARGING",
  "WATER_DAMAGE",
  "CAMERA",
  "BACK_GLASS",
  "MOTHERBOARD",
  "DIAGNOSTICS",
] as const;

const CATEGORY_TEMPLATES: Record<
  string,
  { title: string; desc: string; badge: string; defaultPrice: number; discount: string }
> = {
  SCREEN: {
    title: "Screen Replacement",
    desc: "Original OEM grade glass & 120Hz display with TrueTone calibration",
    badge: "OEM Grade",
    defaultPrice: 1499,
    discount: "50% OFF",
  },
  BATTERY: {
    title: "Battery Replacement",
    desc: "Restore 100% health & backup with fresh 0-cycle OEM cell",
    badge: "Original Part",
    defaultPrice: 999,
    discount: "50% OFF",
  },
  CHARGING: {
    title: "Charging Port Fix",
    desc: "Type-C & Lightning pin fix, sub-board restore & rapid charge",
    badge: "OEM Grade",
    defaultPrice: 699,
    discount: "46% OFF",
  },
  WATER_DAMAGE: {
    title: "Water Damage Repair",
    desc: "Deep ultrasonic diagnostics, chemical wash & short-circuit fix",
    badge: "Express 60m",
    defaultPrice: 799,
    discount: "46% OFF",
  },
  CAMERA: {
    title: "Camera & Lens Repair",
    desc: "Rear camera module replacement with optical image stabilization",
    badge: "Original Lens",
    defaultPrice: 1299,
    discount: "45% OFF",
  },
  BACK_GLASS: {
    title: "Back Glass Replacement",
    desc: "Precision laser back panel restoration and factory seal",
    badge: "Laser Precision",
    defaultPrice: 899,
    discount: "50% OFF",
  },
  MOTHERBOARD: {
    title: "Motherboard & IC Fix",
    desc: "Micro-soldering, audio IC, power circuit & short detection",
    badge: "Expert Lab",
    defaultPrice: 2499,
    discount: "35% OFF",
  },
  DIAGNOSTICS: {
    title: "Complete Device Diagnostic",
    desc: "Comprehensive 32-point hardware, sensor, and battery health audit",
    badge: "Free Diagnostic",
    defaultPrice: 0,
    discount: "100% FREE",
  },
};

// GET /api/catalog/brands
catalogRouter.get("/brands", async (req: Request, res: Response) => {
  try {
    const brands = await prisma.brand.findMany({
      where: { isActive: true },
      orderBy: { popularity: "desc" },
      take: catalogLimit(req, MAX_CATALOG_LIMIT),
      select: {
        id: true,
        name: true,
        slug: true,
        logoUrl: true,
        country: true,
        popularity: true,
        _count: {
          select: {
            models: { where: { isActive: true } },
          },
        },
      },
    });

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      count: brands.length,
      brands: brands.map((b) => ({
        id: b.id,
        name: b.name,
        slug: b.slug,
        logoUrl: b.logoUrl,
        country: b.country,
        modelCount: b._count.models,
        popularity: b.popularity,
      })),
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});

// GET /api/catalog/repairs/popular - Single indexed LIMIT-1 lookup per category
catalogRouter.get("/repairs/popular", async (_req: Request, res: Response) => {
  try {
    const categoryRows = await Promise.all(
      CATEGORY_ORDER.map((cat) =>
        prisma.repairService.findFirst({
          where: {
            isActive: true,
            category: cat,
            model: { isActive: true, brand: { isActive: true } },
          },
          orderBy: { price: "asc" },
          select: {
            id: true,
            title: true,
            category: true,
            description: true,
            price: true,
            turnaroundMinutes: true,
            warrantyDays: true,
            badge: true,
            model: {
              select: {
                name: true,
                brand: { select: { name: true } },
              },
            },
          },
        })
      )
    );

    const repairs = CATEGORY_ORDER.map((cat, idx) => {
      const r = categoryRows[idx];
      const template = CATEGORY_TEMPLATES[cat];
      if (r) {
        return {
          id: r.id,
          title: template ? template.title : r.title,
          category: r.category,
          description: template ? template.desc : r.description,
          price: r.price,
          mrp: r.price > 0 ? Math.round(r.price * 1.8) : null,
          discount: template ? template.discount : "45% OFF",
          turnaroundMinutes: r.turnaroundMinutes,
          warrantyDays: r.warrantyDays,
          badge: template ? template.badge : (r.badge || "OEM Grade"),
          isPopular: true,
          device: `${r.model.brand.name} ${r.model.name}`,
        };
      }
      return {
        id: `template-${cat.toLowerCase()}`,
        title: template.title,
        category: cat,
        description: template.desc,
        price: template.defaultPrice,
        mrp: template.defaultPrice > 0 ? Math.round(template.defaultPrice * 1.8) : null,
        discount: template.discount,
        turnaroundMinutes: 120,
        warrantyDays: 180,
        badge: template.badge,
        isPopular: true,
        device: "All Smartphones",
      };
    });

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      repairs,
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});

// GET /api/catalog/brands/:brandId/models - Single-roundtrip indexed lookup
catalogRouter.get("/brands/:brandId/models", async (req: Request, res: Response) => {
  try {
    const { brandId } = req.params;
    if (brandId.length > 100) {
      return res.status(404).json({ success: false, message: "Brand not found" });
    }
    const series =
      typeof req.query.series === "string" ? req.query.series.trim().slice(0, 60) : undefined;

    const brand = await prisma.brand.findFirst({
      where: {
        isActive: true,
        OR: [{ id: brandId }, { slug: brandId.toLowerCase() }],
      },
      select: {
        id: true,
        name: true,
        slug: true,
        models: {
          where: { isActive: true },
          orderBy: [{ releaseYear: "desc" }, { name: "asc" }],
          take: catalogLimit(req, MAX_CATALOG_LIMIT),
          select: {
            id: true,
            name: true,
            slug: true,
            series: true,
            releaseYear: true,
            imageUrl: true,
            hasOemParts: true,
          },
        },
      },
    });

    if (!brand) {
      return res.status(404).json({ success: false, message: "Brand not found" });
    }

    const seriesSet = new Set<string>();
    for (const m of brand.models) {
      if (m.series) seriesSet.add(m.series);
    }

    const filteredModels =
      series && series !== "All"
        ? brand.models.filter((m) => m.series === series)
        : brand.models;

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      brand: { id: brand.id, name: brand.name, slug: brand.slug },
      series: ["All", ...seriesSet],
      models: filteredModels.map((m) => ({
        id: m.id,
        name: m.name,
        slug: m.slug,
        series: m.series,
        releaseYear: m.releaseYear,
        imageUrl: m.imageUrl,
        hasOemParts: m.hasOemParts,
      })),
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});

// GET /api/catalog/models/:modelId/repairs
catalogRouter.get("/models/:modelId/repairs", async (req: Request, res: Response) => {
  try {
    const { modelId } = req.params;
    if (modelId.length > 100) {
      return res.status(404).json({ success: false, message: "Device model not found" });
    }

    const model = await prisma.deviceModel.findFirst({
      where: {
        isActive: true,
        brand: { isActive: true },
        OR: [{ id: modelId }, { slug: modelId.toLowerCase() }],
      },
      select: {
        id: true,
        name: true,
        releaseYear: true,
        hasOemParts: true,
        brand: { select: { name: true } },
        repairs: {
          where: { isActive: true },
          orderBy: [{ isPopular: "desc" }, { price: "asc" }],
          take: catalogLimit(req, MAX_CATALOG_LIMIT),
          select: {
            id: true,
            title: true,
            category: true,
            description: true,
            price: true,
            turnaroundMinutes: true,
            warrantyDays: true,
            badge: true,
            isPopular: true,
          },
        },
      },
    });

    if (!model) {
      return res.status(404).json({ success: false, message: "Device model not found" });
    }

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      device: {
        id: model.id,
        name: model.name,
        brand: model.brand.name,
        releaseYear: model.releaseYear,
        hasOemParts: model.hasOemParts,
      },
      repairs: model.repairs,
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});

// GET /api/catalog/search?q=iphone&limit=20 - Global model & brand search across 1,619 phones
catalogRouter.get("/search", searchLimiter, async (req: Request, res: Response) => {
  try {
    const q = String(req.query.q || "").trim();
    if (q.length > MAX_SEARCH_LENGTH) {
      return res.status(400).json({ success: false, message: "Search query is too long" });
    }
    const limit = Math.min(25, Math.max(1, Number(req.query.limit) || 20));
    if (!q) {
      return res.json({ success: true, query: "", models: [] });
    }

    const models = await prisma.deviceModel.findMany({
      where: {
        isActive: true,
        brand: { isActive: true },
        OR: [
          { name: { contains: q, mode: "insensitive" } },
          { series: { contains: q, mode: "insensitive" } },
          { brand: { name: { contains: q, mode: "insensitive" } } },
        ],
      },
      orderBy: [{ releaseYear: "desc" }, { brand: { popularity: "desc" } }, { name: "asc" }],
      take: limit,
      select: {
        id: true,
        name: true,
        slug: true,
        series: true,
        releaseYear: true,
        imageUrl: true,
        brand: { select: { slug: true, name: true } },
        repairs: {
          where: { isActive: true, price: { gt: 0 } },
          orderBy: { price: "asc" },
          take: 1,
          select: { price: true },
        },
      },
    });

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      query: q,
      models: models.map((m) => ({
        id: m.id,
        brandId: m.brand.slug,
        brandName: m.brand.name,
        name: m.name,
        slug: m.slug,
        series: m.series,
        releaseYear: m.releaseYear,
        imageUrl: m.imageUrl,
        startingPrice: m.repairs[0]?.price ?? null,
      })),
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});

// GET /api/catalog/flagships - Curated multi-brand recent flagship cutouts for Home strip
catalogRouter.get("/flagships", async (_req: Request, res: Response) => {
  try {
    const flagshipSlugs = [
      "apple",
      "samsung",
      "oneplus",
      "nothing",
      "pixel",
      "xiaomi",
      "redmi",
      "poco",
      "vivo",
      "realme",
    ];

    const rows = await Promise.all(
      flagshipSlugs.map((slug) =>
        prisma.deviceModel.findFirst({
          where: {
            isActive: true,
            imageUrl: { not: null },
            brand: { isActive: true, slug },
          },
          orderBy: [{ releaseYear: "desc" }, { id: "asc" }],
          select: {
            id: true,
            name: true,
            slug: true,
            series: true,
            releaseYear: true,
            imageUrl: true,
            brand: { select: { slug: true, name: true } },
            repairs: {
              where: { isActive: true, price: { gt: 0 } },
              orderBy: { price: "asc" },
              take: 1,
              select: { price: true },
            },
          },
        })
      )
    );

    const picked = rows.filter((r): r is NonNullable<typeof r> => r !== null);

    res.setHeader("Cache-Control", CATALOG_CACHE_HEADER);
    return res.json({
      success: true,
      models: picked.map((m) => ({
        id: m.id,
        brandId: m.brand.slug,
        brandName: m.brand.name,
        name: m.name,
        slug: m.slug,
        series: m.series,
        releaseYear: m.releaseYear,
        imageUrl: m.imageUrl,
        startingPrice: m.repairs[0]?.price ?? null,
      })),
    });
  } catch (error) {
    return handleCatalogError(res, error, "catalog request");
  }
});
