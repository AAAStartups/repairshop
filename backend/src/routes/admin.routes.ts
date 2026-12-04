import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";

export const adminRouter = Router();

// All /api/admin routes require authenticated ADMIN role
adminRouter.use(authenticate, requireRole("ADMIN"));

function slugify(input: string): string {
  const slug = input
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
  return slug || `item-${Date.now().toString(36)}`;
}

function handleAdminError(res: Response, error: any, defaultStatus = 400) {
  if (error?.code === "P2025") {
    return res.status(404).json({ success: false, message: "Requested record was not found" });
  }
  if (error?.code === "P2002") {
    return res.status(409).json({ success: false, message: "A record with this identifier already exists" });
  }
  if (error?.code === "P2003") {
    return res.status(400).json({ success: false, message: "Referenced parent record does not exist" });
  }
  return res.status(defaultStatus).json({
    success: false,
    message: error?.errors?.[0]?.message || error?.message || "Request failed",
  });
}

// GET /api/admin/overview - Operational KPIs
adminRouter.get("/overview", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const [
      totalOrders,
      activeOrders,
      completedOrders,
      cancelledOrders,
      revenueAgg,
      activeTechnicians,
      totalTechnicians,
      totalCustomers,
      totalBrands,
      totalModels,
      totalRepairs,
    ] = await Promise.all([
      prisma.booking.count(),
      prisma.booking.count({ where: { status: { notIn: ["CANCELLED", "PAYMENT_COMPLETED"] } } }),
      prisma.booking.count({ where: { status: "PAYMENT_COMPLETED" } }),
      prisma.booking.count({ where: { status: "CANCELLED" } }),
      prisma.booking.aggregate({
        _sum: { totalAmount: true },
        where: { status: { not: "CANCELLED" } },
      }),
      prisma.technician.count({ where: { isActive: true } }),
      prisma.technician.count(),
      prisma.user.count({ where: { role: "CUSTOMER" } }),
      prisma.brand.count({ where: { isActive: true } }),
      prisma.deviceModel.count({ where: { isActive: true } }),
      prisma.repairService.count({ where: { isActive: true } }),
    ]);

    return res.json({
      success: true,
      overview: {
        totalOrders,
        activeOrders,
        completedOrders,
        cancelledOrders,
        totalRevenue: revenueAgg._sum.totalAmount || 0,
        activeTechnicians,
        totalTechnicians,
        totalCustomers,
        totalBrands,
        totalModels,
        totalRepairs,
      },
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

// GET /api/admin/orders - Full order list for dispatch & management
adminRouter.get("/orders", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const statusFilter = typeof req.query.status === "string" ? req.query.status.trim() : "";
    const q = typeof req.query.q === "string" ? req.query.q.trim() : "";
    const where: any = {};
    if (statusFilter === "ACTIVE") {
      where.status = { notIn: ["CANCELLED", "PAYMENT_COMPLETED"] };
    } else if (statusFilter === "COMPLETED") {
      where.status = "PAYMENT_COMPLETED";
    } else if (statusFilter === "CANCELLED") {
      where.status = "CANCELLED";
    }
    if (q) {
      where.OR = [
        { bookingNumber: { contains: q, mode: "insensitive" } },
        { user: { fullName: { contains: q, mode: "insensitive" } } },
        { user: { phoneNumber: { contains: q, mode: "insensitive" } } },
        { deviceModel: { name: { contains: q, mode: "insensitive" } } },
      ];
    }

    const bookings = await prisma.booking.findMany({
      where,
      orderBy: { createdAt: "desc" },
      take: 80,
      include: {
        user: true,
        deviceModel: { include: { brand: true } },
        address: true,
        assignedTech: true,
        repairItems: { include: { repairService: true } },
        timelineEvents: { orderBy: { stageIndex: "asc" } },
      },
    });

    const orders = bookings.map((b) => {
      const currentEvent = b.timelineEvents.find((t) => t.isCurrent) || b.timelineEvents[0];
      let deviceImages: string[] = [];
      try {
        if (b.deviceImagesJson) {
          const parsed = JSON.parse(b.deviceImagesJson);
          if (Array.isArray(parsed)) deviceImages = parsed.map(String);
        }
      } catch {
        deviceImages = [];
      }

      return {
        id: b.id,
        bookingNumber: b.bookingNumber,
        device: `${b.deviceModel.brand.name} ${b.deviceModel.name}`,
        customerName: b.user.fullName || "KaptonLab Customer",
        customerPhone: b.user.phoneNumber,
        address: `${b.address.addressLine1}, ${b.address.city} - ${b.address.postalCode}`,
        city: b.address.city,
        scheduledDate: b.scheduledDate,
        timeSlot: b.timeSlot,
        problemNotes: b.problemNotes,
        deviceImages,
        totalAmount: b.totalAmount,
        advancePaid: b.advancePaid,
        paymentStatus: b.paymentStatus,
        status: b.status,
        currentStageIndex: currentEvent?.stageIndex ?? 1,
        currentStageTitle: currentEvent?.title || "Booking Confirmed",
        services: b.repairItems.map((r) => `${r.repairService.title} (₹${r.priceAtBooking.toFixed(0)})`),
        technician: b.assignedTech
          ? {
              id: b.assignedTech.id,
              name: b.assignedTech.fullName,
              phone: b.assignedTech.phoneNumber,
              vehicle: b.assignedTech.vehicleType,
            }
          : null,
        createdAt: b.createdAt,
      };
    });

    return res.json({ success: true, count: orders.length, orders });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const assignTechSchema = z.object({
  technicianId: z.string().min(1),
});

// PATCH /api/admin/orders/:id/assign-tech
adminRouter.patch("/orders/:id/assign-tech", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const { technicianId } = assignTechSchema.parse(req.body);

    const [booking, tech] = await Promise.all([
      prisma.booking.findFirst({ where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] } }),
      prisma.technician.findUnique({ where: { id: technicianId } }),
    ]);

    if (!booking) return res.status(404).json({ success: false, message: "Order not found" });
    if (!tech) return res.status(404).json({ success: false, message: "Technician not found" });

    const updated = await prisma.booking.update({
      where: { id: booking.id },
      data: { assignedTechId: tech.id },
    });

    return res.json({
      success: true,
      message: `Assigned ${tech.fullName} to ${booking.bookingNumber}`,
      bookingId: updated.id,
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

const ALLOWED_ORDER_STATUSES = [
  "BOOKING_CONFIRMED",
  "TECH_ASSIGNED",
  "EN_ROUTE_TO_PICKUP",
  "PICKUP_INSPECTION",
  "DEVICE_SEALED",
  "IN_TRANSIT_TO_LAB",
  "LAB_DIAGNOSTICS",
  "REPAIR_IN_PROGRESS",
  "QC_TESTING",
  "DISPATCHED_FOR_RETURN",
  "DELIVERED",
  "DELIVERED_AND_VERIFIED",
  "PAYMENT_COMPLETED",
  "CANCELLED",
] as const;

const updateOrderStatusSchema = z
  .object({
    status: z.enum(ALLOWED_ORDER_STATUSES).optional(),
    paymentStatus: z.enum(["PENDING", "PAID", "PARTIAL", "REFUNDED"]).optional(),
    advancePaid: z.number().min(0).optional(),
  })
  .refine(
    (d) => d.status !== undefined || d.paymentStatus !== undefined || d.advancePaid !== undefined,
    { message: "Provide status, paymentStatus, or advancePaid to update" }
  );

// PATCH /api/admin/orders/:id/status - Admin order status & payment control
adminRouter.patch("/orders/:id/status", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const data = updateOrderStatusSchema.parse(req.body);

    const booking = await prisma.booking.findFirst({
      where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] },
      include: { timelineEvents: { orderBy: { stageIndex: "asc" } } },
    });
    if (!booking) return res.status(404).json({ success: false, message: "Order not found" });

    const effectivePaymentStatus =
      data.paymentStatus ??
      (data.status === "PAYMENT_COMPLETED" && booking.paymentStatus === "PENDING"
        ? "PAID"
        : undefined);

    const updated = await prisma.$transaction(async (tx) => {
      const saved = await tx.booking.update({
        where: { id: booking.id },
        data: {
          ...(data.status ? { status: data.status } : {}),
          ...(effectivePaymentStatus ? { paymentStatus: effectivePaymentStatus } : {}),
          ...(data.advancePaid !== undefined ? { advancePaid: data.advancePaid } : {}),
        },
      });

      if (data.status === "CANCELLED") {
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, isCurrent: true },
          data: { isCurrent: false },
        });
      } else if (data.status === "PAYMENT_COMPLETED") {
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id },
          data: { isCompleted: true, isCurrent: false },
        });
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 12 },
          data: { isCompleted: true, isCurrent: true, timestamp: new Date() },
        });
      } else if (data.status) {
        const target = booking.timelineEvents.find((e) => e.stageCode === data.status);
        if (target) {
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: { lt: target.stageIndex } },
            data: { isCompleted: true, isCurrent: false },
          });
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: target.stageIndex },
            data: { isCompleted: false, isCurrent: true, timestamp: new Date() },
          });
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: { gt: target.stageIndex } },
            data: { isCompleted: false, isCurrent: false },
          });
        }
      }

      return saved;
    });

    return res.json({ success: true, order: updated });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Technicians & Staff
// ---------------------------------------------------------------------------
adminRouter.get("/technicians", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const techs = await prisma.technician.findMany({
      orderBy: [{ isActive: "desc" }, { rating: "desc" }],
      include: { _count: { select: { bookings: true } } },
    });

    return res.json({
      success: true,
      technicians: techs.map((t) => ({
        id: t.id,
        fullName: t.fullName,
        phoneNumber: t.phoneNumber,
        vehicleType: t.vehicleType,
        rating: t.rating,
        totalJobs: t.totalJobs,
        isActive: t.isActive,
        assignedCount: t._count.bookings,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const createTechSchema = z.object({
  fullName: z.string().trim().min(2).max(80),
  phoneNumber: z
    .string()
    .trim()
    .min(10)
    .max(20)
    .refine((v) => {
      const len = v.replace(/\D/g, "").length;
      return len >= 10 && len <= 15;
    }, "Enter a valid phone number"),
  vehicleType: z.string().trim().min(2).max(80).default("KaptonLab Express EV"),
  role: z.enum(["TECHNICIAN", "ADMIN"]).default("TECHNICIAN"),
});

adminRouter.post("/technicians", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createTechSchema.parse(req.body);
    const digits = data.phoneNumber.replace(/\D/g, "");
    const normalizedPhone =
      digits.length === 10
        ? `+91${digits}`
        : digits.length === 11 && digits.startsWith("0")
          ? `+91${digits.slice(1)}`
          : `+${digits}`;

    const [tech] = await prisma.$transaction([
      prisma.technician.upsert({
        where: { phoneNumber: normalizedPhone },
        update: {
          fullName: data.fullName,
          vehicleType: data.vehicleType,
          isActive: true,
        },
        create: {
          fullName: data.fullName,
          phoneNumber: normalizedPhone,
          vehicleType: data.vehicleType,
          rating: 4.9,
          isActive: true,
        },
      }),
      prisma.user.upsert({
        where: { phoneNumber: normalizedPhone },
        update: {
          fullName: data.fullName,
          role: data.role,
          isVerified: true,
        },
        create: {
          phoneNumber: normalizedPhone,
          fullName: data.fullName,
          role: data.role,
          isVerified: true,
        },
      }),
    ]);

    return res.status(201).json({
      success: true,
      message: `${tech.fullName} provisioned with ${data.role} access`,
      technician: tech,
    });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

const updateTechSchema = z.object({
  fullName: z.string().trim().min(2).max(80).optional(),
  vehicleType: z.string().trim().min(2).max(80).optional(),
  rating: z.number().min(1).max(5).optional(),
  isActive: z.boolean().optional(),
});

adminRouter.patch("/technicians/:id", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const data = updateTechSchema.parse(req.body);
    const existing = await prisma.technician.findUnique({ where: { id } });
    if (!existing) {
      return res.status(404).json({ success: false, message: "Technician not found" });
    }

    const tech = await prisma.$transaction(async (tx) => {
      const updated = await tx.technician.update({
        where: { id },
        data,
      });

      if (data.isActive !== undefined) {
        const digits = existing.phoneNumber.replace(/\D/g, "");
        const last10 = digits.slice(-10);
        const candidates = Array.from(
          new Set([existing.phoneNumber, `+91${last10}`, `91${last10}`, last10])
        );
        await tx.user.updateMany({
          where: { phoneNumber: { in: candidates } },
          data: {
            isVerified: data.isActive,
            ...(data.isActive === false ? { tokenVersion: { increment: 1 } } : {}),
          },
        });
      }

      return updated;
    });

    return res.json({ success: true, technician: tech });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Customers Directory
// ---------------------------------------------------------------------------
adminRouter.get("/customers", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const users = await prisma.user.findMany({
      orderBy: { createdAt: "desc" },
      take: 100,
      include: { _count: { select: { bookings: true, addresses: true } } },
    });

    return res.json({
      success: true,
      customers: users.map((u) => ({
        id: u.id,
        fullName: u.fullName || "KaptonLab Member",
        phoneNumber: u.phoneNumber,
        email: u.email,
        role: u.role,
        isVerified: u.isVerified,
        bookingCount: u._count.bookings,
        addressCount: u._count.addresses,
        createdAt: u.createdAt,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

// ---------------------------------------------------------------------------
// Full Catalog & Pricing Control (Brands -> Models -> Repair Services)
// ---------------------------------------------------------------------------
adminRouter.get("/catalog/summary", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const brands = await prisma.brand.findMany({
      orderBy: [{ popularity: "desc" }, { name: "asc" }],
      include: { _count: { select: { models: true } } },
    });
    return res.json({
      success: true,
      brands: brands.map((b) => ({
        id: b.id,
        slug: b.slug,
        name: b.name,
        logoUrl: b.logoUrl,
        isActive: b.isActive,
        popularity: b.popularity,
        modelCount: b._count.models,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const createBrandSchema = z.object({
  name: z.string().trim().min(1).max(60),
  popularity: z.number().int().min(0).max(1000).default(50),
  logoUrl: z
    .string()
    .trim()
    .url()
    .refine((u) => u.startsWith("https://"), "Logo URL must start with https://")
    .optional(),
});

adminRouter.post("/brands", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createBrandSchema.parse(req.body);
    const brand = await prisma.brand.create({
      data: {
        name: data.name,
        slug: slugify(data.name),
        popularity: data.popularity,
        logoUrl: data.logoUrl || null,
        isActive: true,
      },
    });
    return res.status(201).json({ success: true, brand });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

const updateBrandSchema = z.object({
  name: z.string().trim().min(1).max(60).optional(),
  popularity: z.number().int().min(0).max(1000).optional(),
  isActive: z.boolean().optional(),
});

adminRouter.patch("/brands/:id", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateBrandSchema.parse(req.body);
    const brand = await prisma.brand.update({
      where: { id: req.params.id },
      data,
    });
    return res.json({ success: true, brand });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

adminRouter.get("/brands/:brandId/models", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const q = typeof req.query.q === "string" ? req.query.q.trim() : "";
    const models = await prisma.deviceModel.findMany({
      where: {
        brandId: req.params.brandId,
        ...(q ? { name: { contains: q, mode: "insensitive" } } : {}),
      },
      orderBy: [{ isActive: "desc" }, { releaseYear: "desc" }, { name: "asc" }],
      take: 150,
      include: { _count: { select: { repairs: true } } },
    });
    return res.json({
      success: true,
      models: models.map((m) => ({
        id: m.id,
        brandId: m.brandId,
        name: m.name,
        slug: m.slug,
        series: m.series,
        releaseYear: m.releaseYear,
        imageUrl: m.imageUrl,
        isActive: m.isActive,
        repairCount: m._count.repairs,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const createModelSchema = z.object({
  brandId: z.string().min(1),
  name: z.string().trim().min(1).max(80),
  series: z.string().trim().min(1).max(60).default("Standard Series"),
  releaseYear: z.number().int().min(2015).max(2030).default(2025),
});

adminRouter.post("/models", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createModelSchema.parse(req.body);
    const model = await prisma.deviceModel.create({
      data: {
        brandId: data.brandId,
        name: data.name,
        slug: `${slugify(data.name)}-${Date.now().toString(36)}`,
        series: data.series,
        releaseYear: data.releaseYear,
        isActive: true,
      },
    });
    return res.status(201).json({ success: true, model });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

const updateModelSchema = z.object({
  name: z.string().trim().min(1).max(80).optional(),
  series: z.string().trim().min(1).max(60).optional(),
  releaseYear: z.number().int().min(2015).max(2030).optional(),
  isActive: z.boolean().optional(),
});

adminRouter.patch("/models/:id", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateModelSchema.parse(req.body);
    const model = await prisma.deviceModel.update({
      where: { id: req.params.id },
      data,
    });
    return res.json({ success: true, model });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

adminRouter.get("/models/:modelId/repairs", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const repairs = await prisma.repairService.findMany({
      where: { modelId: req.params.modelId },
      orderBy: [{ isActive: "desc" }, { price: "asc" }],
    });
    return res.json({ success: true, repairs });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const createRepairSchema = z.object({
  modelId: z.string().min(1),
  title: z.string().trim().min(2).max(100),
  category: z.string().trim().min(2).max(40).default("SCREEN"),
  description: z.string().trim().min(2).max(240).default("OEM-grade doorstep replacement"),
  price: z.number().min(0).max(500000),
  turnaroundMinutes: z.number().int().min(10).max(10080).default(90),
  warrantyDays: z.number().int().min(0).max(1825).default(180),
});

adminRouter.post("/repairs", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createRepairSchema.parse(req.body);
    const repair = await prisma.repairService.create({
      data: {
        ...data,
        category: data.category.toUpperCase(),
        isActive: true,
      },
    });
    return res.status(201).json({ success: true, repair });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});

const updateRepairSchema = z.object({
  title: z.string().trim().min(2).max(100).optional(),
  description: z.string().trim().min(2).max(240).optional(),
  price: z.number().min(0).max(500000).optional(),
  turnaroundMinutes: z.number().int().min(10).max(10080).optional(),
  warrantyDays: z.number().int().min(0).max(1825).optional(),
  isPopular: z.boolean().optional(),
  isActive: z.boolean().optional(),
});

adminRouter.patch("/repairs/:id", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateRepairSchema.parse(req.body);
    const repair = await prisma.repairService.update({
      where: { id: req.params.id },
      data,
    });
    return res.json({ success: true, repair });
  } catch (error: any) {
    return handleAdminError(res, error);
  }
});
