import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";
import { writeAuditLog } from "../lib/audit.js";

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

function handleAdminError(res: Response, error: any) {
  if (error instanceof z.ZodError) {
    return res
      .status(400)
      .json({ success: false, message: error.errors[0]?.message || "Invalid request" });
  }
  if (error?.code === "P2025") {
    return res.status(404).json({ success: false, message: "Requested record was not found" });
  }
  if (error?.code === "P2002") {
    return res.status(409).json({ success: false, message: "A record with this identifier already exists" });
  }
  if (error?.code === "P2003") {
    return res.status(400).json({ success: false, message: "Referenced parent record does not exist" });
  }
  console.error("[admin] request failed", error);
  return res
    .status(500)
    .json({ success: false, message: "Something went wrong. Please try again." });
}

function adminPagination(req: AuthenticatedRequest, fallback = 50) {
  const limit = Math.min(100, Math.max(1, Number(req.query.limit) || fallback));
  const offset = Math.min(5000, Math.max(0, Number(req.query.offset) || 0));
  return { limit, offset };
}

function cappedQuery(req: AuthenticatedRequest): string {
  return typeof req.query.q === "string" ? req.query.q.trim().slice(0, 80) : "";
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
  } catch (error) {
    return handleAdminError(res, error);
  }
});

// GET /api/admin/orders - Full order list for dispatch & management
adminRouter.get("/orders", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const statusFilter = typeof req.query.status === "string" ? req.query.status.trim().slice(0, 40) : "";
    const q = cappedQuery(req);
    const { limit, offset } = adminPagination(req, 80);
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
      take: limit,
      skip: offset,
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
        customerName: b.user.fullName || "Fixilex Customer",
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
  } catch (error) {
    return handleAdminError(res, error);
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
    if (!tech.isActive) {
      return res.status(400).json({ success: false, message: "Cannot assign an inactive technician" });
    }
    if (booking.status === "CANCELLED" || booking.status === "PAYMENT_COMPLETED") {
      return res.status(409).json({ success: false, message: "Cannot assign a closed order" });
    }

    const now = new Date();
    const assigned = await prisma.$transaction(async (tx) => {
      const result = await tx.booking.updateMany({
        where: { id: booking.id, status: booking.status },
        data: {
          assignedTechId: tech.id,
          ...(booking.status === "BOOKING_CONFIRMED" ? { status: "TECH_ASSIGNED" } : {}),
          lastActorId: req.user!.userId,
          lastActorRole: req.user!.role,
        },
      });
      if (result.count === 0) return false;
      if (booking.status === "BOOKING_CONFIRMED") {
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 1 },
          data: { isCompleted: true, isCurrent: false },
        });
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 2 },
          data: {
            isCurrent: true,
            timestamp: now,
            actorId: req.user!.userId,
            actorRole: req.user!.role,
            metadata: { action: "admin_assign", technicianId: tech.id } as never,
          },
        });
      }
      return true;
    });
    if (!assigned) {
      return res.status(409).json({
        success: false,
        message: "Order changed just now. Please refresh and try again.",
      });
    }

    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.order.assign",
      entity: "Booking",
      entityId: booking.id,
      metadata: { technicianId: tech.id, fromStatus: booking.status },
    });

    return res.json({
      success: true,
      message: `Assigned ${tech.fullName} to ${booking.bookingNumber}`,
      bookingId: booking.id,
    });
  } catch (error) {
    return handleAdminError(res, error);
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
    // Required when an admin completes payment (variance is audited).
    paymentAmount: z.number().min(0).max(1000000).optional(),
    paymentMethod: z.enum(["CASH", "UPI", "CARD"]).optional(),
    customerConfirmed: z.boolean().optional(),
  })
  .refine(
    (d) => d.status !== undefined || d.paymentStatus !== undefined || d.advancePaid !== undefined,
    { message: "Provide status, paymentStatus, or advancePaid to update" }
  );

// Admin status changes may only move one stage forward, or cancel an
// active order. Backward/skipping rewrites and resurrecting closed
// orders are rejected; corrections need a deliberate, audited process.
const ALLOWED_STATUS_TRANSITIONS: Record<string, string[]> = {
  BOOKING_CONFIRMED: ["TECH_ASSIGNED", "CANCELLED"],
  TECH_ASSIGNED: ["EN_ROUTE_TO_PICKUP", "CANCELLED"],
  EN_ROUTE_TO_PICKUP: ["PICKUP_INSPECTION", "CANCELLED"],
  PICKUP_INSPECTION: ["DEVICE_SEALED", "CANCELLED"],
  DEVICE_SEALED: ["IN_TRANSIT_TO_LAB", "CANCELLED"],
  IN_TRANSIT_TO_LAB: ["LAB_DIAGNOSTICS", "CANCELLED"],
  LAB_DIAGNOSTICS: ["REPAIR_IN_PROGRESS", "CANCELLED"],
  REPAIR_IN_PROGRESS: ["QC_TESTING", "CANCELLED"],
  QC_TESTING: ["DISPATCHED_FOR_RETURN", "CANCELLED"],
  DISPATCHED_FOR_RETURN: ["DELIVERED", "DELIVERED_AND_VERIFIED", "CANCELLED"],
  DELIVERED: ["DELIVERED_AND_VERIFIED", "CANCELLED"],
  DELIVERED_AND_VERIFIED: ["PAYMENT_COMPLETED", "CANCELLED"],
  PAYMENT_COMPLETED: [],
  CANCELLED: [],
};

const ALLOWED_PAYMENT_TRANSITIONS: Record<string, string[]> = {
  PENDING: ["PARTIAL", "PAID", "REFUNDED"],
  PARTIAL: ["PAID", "REFUNDED"],
  PAID: ["REFUNDED"],
  REFUNDED: [],
};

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

    if (data.advancePaid !== undefined && data.advancePaid > booking.totalAmount + 0.01) {
      return res.status(400).json({
        success: false,
        message: "advancePaid cannot exceed the booking total",
      });
    }
    if (data.paymentAmount !== undefined && data.paymentAmount > booking.totalAmount + 0.01) {
      return res.status(400).json({
        success: false,
        message: "paymentAmount cannot exceed the booking total",
      });
    }

    if (data.status && data.status !== booking.status) {
      const allowed = ALLOWED_STATUS_TRANSITIONS[booking.status] ?? [];
      if (!allowed.includes(data.status)) {
        return res.status(409).json({
          success: false,
          message: `Status cannot move from ${booking.status} to ${data.status}`,
        });
      }
    }

    const completingPayment =
      data.status === "PAYMENT_COMPLETED" || data.paymentStatus === "PAID";
    const effectivePaymentStatus =
      data.paymentStatus ??
      (data.status === "PAYMENT_COMPLETED" && booking.paymentStatus === "PENDING"
        ? "PAID"
        : undefined);

    if (
      effectivePaymentStatus &&
      effectivePaymentStatus !== booking.paymentStatus &&
      !(ALLOWED_PAYMENT_TRANSITIONS[booking.paymentStatus] ?? []).includes(effectivePaymentStatus)
    ) {
      return res.status(409).json({
        success: false,
        message: `Payment status cannot move from ${booking.paymentStatus} to ${effectivePaymentStatus}`,
      });
    }

    // Completing payment as admin needs the same evidence as technician
    // advance (amount + method + customer confirmation), unless payment
    // was already recorded as PAID. Admin variance is allowed but audited.
    const alreadyPaid = booking.paymentStatus === "PAID" && booking.paymentAmount !== null;
    if (completingPayment && !alreadyPaid) {
      const amount = data.paymentAmount ?? data.advancePaid;
      if (amount === undefined || !data.paymentMethod || data.customerConfirmed !== true) {
        return res.status(400).json({
          success: false,
          message:
            "Payment amount, payment method, and customer confirmation are required to complete payment.",
        });
      }
    }

    const now = new Date();
    const isFirstCompletion =
      data.status === "PAYMENT_COMPLETED" && booking.status !== "PAYMENT_COMPLETED";
    const outcome = await prisma.$transaction(async (tx) => {
      const result = await tx.booking.updateMany({
        where: { id: booking.id, status: booking.status },
        data: {
          ...(data.status ? { status: data.status } : {}),
          ...(effectivePaymentStatus ? { paymentStatus: effectivePaymentStatus } : {}),
          ...(data.advancePaid !== undefined ? { advancePaid: data.advancePaid } : {}),
          ...(completingPayment && !alreadyPaid
            ? {
                paymentAmount: data.paymentAmount ?? data.advancePaid,
                paymentMethod: data.paymentMethod,
                paymentConfirmedAt: now,
                advancePaid:
                  data.advancePaid ??
                  Math.min(
                    booking.totalAmount,
                    booking.advancePaid + (data.paymentAmount ?? 0)
                  ),
              }
            : {}),
          ...(data.status === "PAYMENT_COMPLETED" ? { completedAt: now } : {}),
          lastActorId: req.user!.userId,
          lastActorRole: req.user!.role,
        },
      });
      if (result.count === 0) return null;

      if (data.status === "CANCELLED") {
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, isCurrent: true },
          data: {
            isCurrent: false,
            actorId: req.user!.userId,
            actorRole: req.user!.role,
            metadata: { action: "admin_cancel" } as never,
          },
        });
      } else if (data.status === "PAYMENT_COMPLETED") {
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id },
          data: { isCompleted: true, isCurrent: false },
        });
        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 12 },
          data: {
            isCompleted: true,
            isCurrent: true,
            timestamp: now,
            actorId: req.user!.userId,
            actorRole: req.user!.role,
            metadata: {
              action: "admin_payment_completed",
              paymentAmount: data.paymentAmount ?? data.advancePaid ?? booking.paymentAmount,
              paymentMethod: data.paymentMethod ?? booking.paymentMethod,
              customerConfirmed: data.customerConfirmed ?? alreadyPaid,
            } as never,
          },
        });
        if (isFirstCompletion && booking.assignedTechId) {
          await tx.technician.update({
            where: { id: booking.assignedTechId },
            data: { totalJobs: { increment: 1 } },
          });
        }
      } else if (data.status) {
        const target = booking.timelineEvents.find((e) => e.stageCode === data.status);
        if (target) {
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: { lt: target.stageIndex } },
            data: { isCompleted: true, isCurrent: false },
          });
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: target.stageIndex },
            data: {
              isCompleted: false,
              isCurrent: true,
              timestamp: now,
              actorId: req.user!.userId,
              actorRole: req.user!.role,
              metadata: { action: "admin_status" } as never,
            },
          });
          await tx.orderTimelineEvent.updateMany({
            where: { bookingId: booking.id, stageIndex: { gt: target.stageIndex } },
            data: { isCompleted: false, isCurrent: false },
          });
        }
      }

      return tx.booking.findUnique({ where: { id: booking.id } });
    });

    if (!outcome) {
      return res.status(409).json({
        success: false,
        message: "Order changed just now. Please refresh and try again.",
      });
    }

    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: completingPayment ? "admin.order.payment" : "admin.order.status",
      entity: "Booking",
      entityId: booking.id,
      metadata: {
        fromStatus: booking.status,
        toStatus: data.status ?? booking.status,
        fromPaymentStatus: booking.paymentStatus,
        toPaymentStatus: effectivePaymentStatus ?? booking.paymentStatus,
        ...(data.advancePaid !== undefined ? { advancePaid: data.advancePaid } : {}),
        ...(data.paymentAmount !== undefined ? { paymentAmount: data.paymentAmount } : {}),
        ...(data.paymentMethod ? { paymentMethod: data.paymentMethod } : {}),
      },
    });

    return res.json({ success: true, order: outcome });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Technicians & Staff
// ---------------------------------------------------------------------------
adminRouter.get("/technicians", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { limit, offset } = adminPagination(req, 100);
    const techs = await prisma.technician.findMany({
      orderBy: [{ isActive: "desc" }, { rating: "desc" }],
      take: limit,
      skip: offset,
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
  } catch (error) {
    return handleAdminError(res, error);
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
  vehicleType: z.string().trim().min(2).max(80).default("Fixilex Express EV"),
  role: z.enum(["TECHNICIAN", "ADMIN"]).default("TECHNICIAN"),
  // Explicit step-up confirmation required to create/promote an ADMIN.
  confirmAdminCreation: z.boolean().optional(),
});

adminRouter.post("/technicians", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createTechSchema.parse(req.body);
    if (data.role === "ADMIN" && data.confirmAdminCreation !== true) {
      return res.status(400).json({
        success: false,
        message: "Creating or promoting an ADMIN requires confirmAdminCreation=true",
      });
    }
    const digits = data.phoneNumber.replace(/\D/g, "");
    const normalizedPhone =
      digits.length === 10
        ? `+91${digits}`
        : digits.length === 11 && digits.startsWith("0")
          ? `+91${digits.slice(1)}`
          : `+${digits}`;

    const existingUser = await prisma.user.findUnique({
      where: { phoneNumber: normalizedPhone },
      select: { id: true, role: true },
    });
    // Never demote the last remaining admin through this endpoint.
    if (existingUser?.role === "ADMIN" && data.role !== "ADMIN") {
      const adminCount = await prisma.user.count({ where: { role: "ADMIN" } });
      if (adminCount <= 1) {
        return res.status(409).json({
          success: false,
          message: "Cannot demote the last remaining admin",
        });
      }
    }
    const roleChanged = existingUser !== null && existingUser.role !== data.role;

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
          // Role changes revoke existing sessions immediately.
          ...(roleChanged ? { tokenVersion: { increment: 1 } } : {}),
        },
        create: {
          phoneNumber: normalizedPhone,
          fullName: data.fullName,
          role: data.role,
          isVerified: true,
        },
      }),
    ]);

    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action:
        data.role === "ADMIN"
          ? "admin.user.promote_admin"
          : existingUser
            ? "admin.technician.update"
            : "admin.technician.create",
      entity: "Technician",
      entityId: tech.id,
      metadata: { role: data.role, roleChanged },
    });

    return res.status(201).json({
      success: true,
      message: `${tech.fullName} provisioned with ${data.role} access`,
      technician: tech,
    });
  } catch (error) {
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
    if (data.isActive === false) {
      // Deactivating also unverifies the linked user; never strand the
      // business without an admin.
      const linkedAdmin = await prisma.user.findFirst({
        where: { phoneNumber: existing.phoneNumber, role: "ADMIN" },
        select: { id: true },
      });
      if (linkedAdmin) {
        const adminCount = await prisma.user.count({ where: { role: "ADMIN" } });
        if (adminCount <= 1) {
          return res.status(409).json({
            success: false,
            message: "Cannot deactivate the last remaining admin",
          });
        }
      }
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

    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.technician.update",
      entity: "Technician",
      entityId: tech.id,
      metadata: {
        ...(data.isActive !== undefined ? { isActive: data.isActive } : {}),
        ...(data.rating !== undefined ? { rating: data.rating } : {}),
      },
    });

    return res.json({ success: true, technician: tech });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

// PATCH /api/admin/users/:id/revoke - Demote a staff user to CUSTOMER and
// revoke all existing sessions (tokenVersion bump). Last-admin guarded.
adminRouter.patch("/users/:id/revoke", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const target = await prisma.user.findUnique({ where: { id: req.params.id } });
    if (!target) {
      return res.status(404).json({ success: false, message: "User not found" });
    }
    if (target.role === "ADMIN") {
      const adminCount = await prisma.user.count({ where: { role: "ADMIN" } });
      if (adminCount <= 1) {
        return res.status(409).json({
          success: false,
          message: "Cannot revoke the last remaining admin",
        });
      }
    }
    const previousRole = target.role;
    const updated = await prisma.$transaction(async (tx) => {
      const user = await tx.user.update({
        where: { id: target.id },
        data: { role: "CUSTOMER", tokenVersion: { increment: 1 } },
        select: { id: true, role: true, isVerified: true },
      });
      await tx.technician.updateMany({
        where: { phoneNumber: target.phoneNumber },
        data: { isActive: false },
      });
      return user;
    });
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.user.revoke",
      entity: "User",
      entityId: target.id,
      metadata: { previousRole },
    });
    return res.json({
      success: true,
      message: "User demoted to CUSTOMER and sessions revoked",
      user: updated,
    });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Customers Directory
// ---------------------------------------------------------------------------
adminRouter.get("/customers", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { limit, offset } = adminPagination(req, 100);
    const users = await prisma.user.findMany({
      orderBy: { createdAt: "desc" },
      take: limit,
      skip: offset,
      include: { _count: { select: { bookings: true, addresses: true } } },
    });

    return res.json({
      success: true,
      customers: users.map((u) => ({
        id: u.id,
        fullName: u.fullName || "Fixilex Member",
        phoneNumber: u.phoneNumber,
        email: u.email,
        role: u.role,
        isVerified: u.isVerified,
        bookingCount: u._count.bookings,
        addressCount: u._count.addresses,
        createdAt: u.createdAt,
      })),
    });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Full Catalog & Pricing Control (Brands -> Models -> Repair Services)
// ---------------------------------------------------------------------------
adminRouter.get("/catalog/summary", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { limit, offset } = adminPagination(req, 100);
    const brands = await prisma.brand.findMany({
      orderBy: [{ popularity: "desc" }, { name: "asc" }],
      take: limit,
      skip: offset,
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
  } catch (error) {
    return handleAdminError(res, error);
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.brand.create",
      entity: "Brand",
      entityId: brand.id,
    });
    return res.status(201).json({ success: true, brand });
  } catch (error) {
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.brand.update",
      entity: "Brand",
      entityId: brand.id,
    });
    return res.json({ success: true, brand });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

adminRouter.get("/brands/:brandId/models", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const q = cappedQuery(req);
    const { limit, offset } = adminPagination(req, 100);
    const models = await prisma.deviceModel.findMany({
      where: {
        brandId: req.params.brandId,
        ...(q ? { name: { contains: q, mode: "insensitive" } } : {}),
      },
      orderBy: [{ isActive: "desc" }, { releaseYear: "desc" }, { name: "asc" }],
      take: limit,
      skip: offset,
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
  } catch (error) {
    return handleAdminError(res, error);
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.model.create",
      entity: "DeviceModel",
      entityId: model.id,
    });
    return res.status(201).json({ success: true, model });
  } catch (error) {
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.model.update",
      entity: "DeviceModel",
      entityId: model.id,
    });
    return res.json({ success: true, model });
  } catch (error) {
    return handleAdminError(res, error);
  }
});

adminRouter.get("/models/:modelId/repairs", async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { limit, offset } = adminPagination(req, 100);
    const repairs = await prisma.repairService.findMany({
      where: { modelId: req.params.modelId },
      orderBy: [{ isActive: "desc" }, { price: "asc" }],
      take: limit,
      skip: offset,
    });
    return res.json({ success: true, repairs });
  } catch (error) {
    return handleAdminError(res, error);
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.repair.create",
      entity: "RepairService",
      entityId: repair.id,
    });
    return res.status(201).json({ success: true, repair });
  } catch (error) {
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
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "admin.catalog.repair.update",
      entity: "RepairService",
      entityId: repair.id,
    });
    return res.json({ success: true, repair });
  } catch (error) {
    return handleAdminError(res, error);
  }
});
