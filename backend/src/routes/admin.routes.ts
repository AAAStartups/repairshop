import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";

export const adminRouter = Router();

// All /api/admin routes require authenticated ADMIN role
adminRouter.use(authenticate, requireRole("ADMIN"));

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
    const where: any = {};
    if (statusFilter === "ACTIVE") {
      where.status = { notIn: ["CANCELLED", "PAYMENT_COMPLETED"] };
    } else if (statusFilter === "COMPLETED") {
      where.status = "PAYMENT_COMPLETED";
    } else if (statusFilter === "CANCELLED") {
      where.status = "CANCELLED";
    }

    const bookings = await prisma.booking.findMany({
      where,
      orderBy: { createdAt: "desc" },
      take: 60,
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
        totalAmount: b.totalAmount,
        status: b.status,
        currentStageIndex: currentEvent?.stageIndex ?? 1,
        currentStageTitle: currentEvent?.title || "Booking Confirmed",
        services: b.repairItems.map((r) => r.repairService.title),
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

// PATCH /api/admin/orders/:id/assign-tech - Assign or reassign technician
adminRouter.patch("/orders/:id/assign-tech", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const { technicianId } = assignTechSchema.parse(req.body);

    const [booking, tech] = await Promise.all([
      prisma.booking.findFirst({ where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] } }),
      prisma.technician.findUnique({ where: { id: technicianId } }),
    ]);

    if (!booking) {
      return res.status(404).json({ success: false, message: "Order not found" });
    }
    if (!tech) {
      return res.status(404).json({ success: false, message: "Technician not found" });
    }

    const updated = await prisma.booking.update({
      where: { id: booking.id },
      data: { assignedTechId: tech.id },
      include: { assignedTech: true },
    });

    return res.json({
      success: true,
      message: `Assigned ${tech.fullName} to ${booking.bookingNumber}`,
      technician: {
        id: tech.id,
        name: tech.fullName,
        phone: tech.phoneNumber,
        vehicle: tech.vehicleType,
      },
      bookingId: updated.id,
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// GET /api/admin/technicians - List all field technicians
adminRouter.get("/technicians", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const techs = await prisma.technician.findMany({
      orderBy: [{ isActive: "desc" }, { rating: "desc" }],
      include: {
        _count: { select: { bookings: true } },
      },
    });

    return res.json({
      success: true,
      technicians: techs.map((t) => ({
        id: t.id,
        fullName: t.fullName,
        phoneNumber: t.phoneNumber,
        vehicleType: t.vehicleType,
        rating: t.rating,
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
  vehicleType: z.string().trim().min(2).max(60).default("QuickFix Express EV"),
});

// POST /api/admin/technicians - Provision technician + TECHNICIAN user login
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
          role: "TECHNICIAN",
          isVerified: true,
        },
        create: {
          phoneNumber: normalizedPhone,
          fullName: data.fullName,
          role: "TECHNICIAN",
          isVerified: true,
        },
      }),
    ]);

    return res.status(201).json({
      success: true,
      message: `${tech.fullName} provisioned with TECHNICIAN portal access`,
      technician: {
        id: tech.id,
        fullName: tech.fullName,
        phoneNumber: tech.phoneNumber,
        vehicleType: tech.vehicleType,
        rating: tech.rating,
        isActive: tech.isActive,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// PATCH /api/admin/technicians/:id - Toggle technician active state
adminRouter.patch("/technicians/:id", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const isActive = typeof req.body?.isActive === "boolean" ? req.body.isActive : undefined;
    if (isActive === undefined) {
      return res.status(400).json({ success: false, message: "isActive boolean is required" });
    }
    const tech = await prisma.technician.update({
      where: { id },
      data: { isActive },
    });
    return res.json({ success: true, technician: tech });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.message });
  }
});

// GET /api/admin/catalog/summary - Brand & model inventory overview
adminRouter.get("/catalog/summary", async (_req: AuthenticatedRequest, res: Response) => {
  try {
    const brands = await prisma.brand.findMany({
      orderBy: [{ popularity: "desc" }, { name: "asc" }],
      include: {
        _count: { select: { models: true } },
      },
    });
    return res.json({
      success: true,
      brands: brands.map((b) => ({
        id: b.id,
        slug: b.slug,
        name: b.name,
        isActive: b.isActive,
        popularity: b.popularity,
        modelCount: b._count.models,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});
