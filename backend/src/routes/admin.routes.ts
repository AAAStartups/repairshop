import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";

export const adminRouter = Router();

// All /api/admin routes require authenticated ADMIN role
adminRouter.use(authenticate, requireRole("ADMIN"));

function slugify(input: string): string {
  return input
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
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
        customerName: b.user.fullName || "QuickFix Customer",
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

const updateOrderStatusSchema = z.object({
  status: z.string().trim().min(1).optional(),
  paymentStatus: z.enum(["PENDING", "PAID", "PARTIAL", "REFUNDED"]).optional(),
  advancePaid: z.number().min(0).optional(),
});

// PATCH /api/admin/orders/:id/status - Admin order status & payment control
adminRouter.patch("/orders/:id/status", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const data = updateOrderStatusSchema.parse(req.body);

    const booking = await prisma.booking.findFirst({
      where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] },
    });
    if (!booking) return res.status(404).json({ success: false, message: "Order not found" });

    const updated = await prisma.booking.update({
      where: { id: booking.id },
      data: {
        ...(data.status ? { status: data.status } : {}),
        ...(data.paymentStatus ? { paymentStatus: data.paymentStatus } : {}),
        ...(data.advancePaid !== undefined ? { advancePaid: data.advancePaid } : {}),
      },
    });

    if (data.status === "CANCELLED") {
      await prisma.orderTimelineEvent.updateMany({
        where: { bookingId: booking.id },
        data: { isCurrent: false },
      });
    }

    return res.json({ success: true, order: updated });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
  phoneNumber: z.string().trim().min(10).max(20),
  vehicleType: z.string().trim().min(2).max(80).default("QuickFix Express EV"),
  role: z.enum(["TECHNICIAN", "ADMIN"]).default("TECHNICIAN"),
});

adminRouter.post("/technicians", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createTechSchema.parse(req.body);
    const digits = data.phoneNumber.replace(/\D/g, "");
    const normalizedPhone =
      digits.length === 10
        ? `+91${digits}`
        : data.phoneNumber.startsWith("+")
          ? data.phoneNumber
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
    const tech = await prisma.technician.update({
      where: { id },
      data,
    });
    return res.json({ success: true, technician: tech });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
        fullName: u.fullName || "QuickFix Member",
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
  logoUrl: z.string().trim().optional(),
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
        isActive: true,
      },
    });
    return res.status(201).json({ success: true, repair });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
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
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});
