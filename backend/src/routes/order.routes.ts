import { notifyOrder, liveDetails } from "./operations.js";
import crypto from "node:crypto";
import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";
import { getClientIp, rateLimit } from "../middleware/rateLimit.js";
import { writeAuditLog } from "../lib/audit.js";

export const orderRouter = Router();

function handleRouteError(res: Response, error: unknown, context: string) {
  if (error instanceof z.ZodError) {
    return res
      .status(400)
      .json({ success: false, message: error.issues[0]?.message || "Invalid request" });
  }
  console.error(`[orders] ${context} failed`, error);
  return res
    .status(500)
    .json({ success: false, message: "Something went wrong. Please try again." });
}

const trackLimiter = rateLimit({
  prefix: "order_track",
  max: 60,
  windowMs: 10 * 60 * 1000,
  keyFn: (req) => (req as AuthenticatedRequest).user?.userId || getClientIp(req),
});

/** Resolve the caller's Technician row. TECHNICIAN role without a row fails closed. */
async function resolveTechnician(req: AuthenticatedRequest) {
  return prisma.technician.findUnique({
    where: { phoneNumber: req.user!.phoneNumber },
  });
}

function warrantySerial(booking: { id: string; bookingNumber: string }): string {
  const digest = crypto
    .createHash("sha256")
    .update(`fixilex-warranty:${booking.id}:${booking.bookingNumber}`)
    .digest("hex")
    .slice(0, 8)
    .toUpperCase();
  return `FXW-${booking.bookingNumber}-${digest}`;
}

function isCompletedAndPaid(booking: { status: string; paymentStatus: string }): boolean {
  return booking.status === "PAYMENT_COMPLETED" && booking.paymentStatus === "PAID";
}

// GET /api/orders/queue - Technician dispatch queue (TECHNICIAN / ADMIN only).
// Unassigned jobs are masked for technicians: no customer name/phone, exact
// address, coordinates, notes, or images until the job is claimed.
orderRouter.get(
  "/queue",
  authenticate,
  requireRole("TECHNICIAN", "ADMIN"),
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const filter = typeof req.query.filter === "string" ? req.query.filter.trim() : "active";
      const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 35));
      const myTech = await resolveTechnician(req);
      if (req.user!.role === "TECHNICIAN" && !myTech) {
        return res.status(403).json({
          success: false,
          message: "Technician profile not found. Please contact operations.",
        });
      }

      const statusClause =
        filter === "completed"
          ? { status: "PAYMENT_COMPLETED" }
          : { status: { notIn: ["CANCELLED", "PAYMENT_COMPLETED"] } };

      const whereClause =
        req.user!.role === "TECHNICIAN"
          ? {
              ...statusClause,
              OR: [{ assignedTechId: myTech!.id }, { assignedTechId: null }],
            }
          : statusClause;

      const bookings = await prisma.booking.findMany({
        where: whereClause,
        orderBy: { createdAt: "desc" },
        take: limit,
        include: {
          user: true,
          deviceModel: { include: { brand: true } },
          address: true,
          assignedTech: true,
          repairItems: { include: { repairService: true } },
          timelineEvents: { orderBy: { stageIndex: "asc" } },
        },
      });

      const jobs = bookings.map((b) => {
        const currentEvent =
          b.timelineEvents.find((t) => t.isCurrent) || b.timelineEvents[0];
        const stageIdx = currentEvent?.stageIndex ?? 1;
        const nextEvent = b.timelineEvents.find(
          (t) => t.stageIndex === stageIdx + 1
        );
        const isUnassigned = !b.assignedTechId;
        const masked = req.user!.role === "TECHNICIAN" && isUnassigned;
        let deviceImages: string[] = [];
        if (!masked) {
          try {
            if (b.deviceImagesJson) {
              const parsed = JSON.parse(b.deviceImagesJson);
              if (Array.isArray(parsed)) deviceImages = parsed.map(String).slice(0, 5);
            }
          } catch {
            deviceImages = [];
          }
        }
        return {
          id: b.id,
          bookingNumber: b.bookingNumber,
          device: `${b.deviceModel.brand.name} ${b.deviceModel.name}`,
          masked,
          isUnassigned,
          customerName: masked ? null : b.user.fullName || "Fixilex Customer",
          customerPhone: masked ? null : b.user.phoneNumber,
          address: masked
            ? null
            : `${b.address.addressLine1}, ${b.address.city} - ${b.address.postalCode}`,
          city: b.address.city,
          area: b.address.city,
          latitude: masked ? null : b.address.latitude,
          longitude: masked ? null : b.address.longitude,
          scheduledDate: b.scheduledDate,
          timeSlot: b.timeSlot,
          problemNotes: masked ? null : b.problemNotes,
          deviceImages,
          services: b.repairItems.map((r) => r.repairService.title),
          totalAmount: b.totalAmount,
          amountDue: amountOutstanding(b),
          status: b.status,
          currentStageIndex: stageIdx,
          currentStageCode: currentEvent?.stageCode || "BOOKING_CONFIRMED",
          currentStageTitle: currentEvent?.title || "Booking Confirmed",
          nextStageTitle: nextEvent?.title || null,
          timeline: b.timelineEvents.map((t) => ({
            stageIndex: t.stageIndex,
            title: t.title,
            description: t.description,
            isCompleted: t.isCompleted,
            isCurrent: t.isCurrent,
          })),
          technician: b.assignedTech
            ? {
                id: b.assignedTech.id,
                name: b.assignedTech.fullName,
                rating: b.assignedTech.rating,
                vehicle: b.assignedTech.vehicleType,
              }
            : null,
        };
      });

      return res.json({
        success: true,
        count: jobs.length,
        technicianSummary: myTech
          ? {
              id: myTech.id,
              name: myTech.fullName,
              rating: myTech.rating,
              totalJobs: myTech.totalJobs,
              vehicle: myTech.vehicleType || "Fixilex Express Unit",
            }
          : null,
        jobs,
      });
    } catch (error) {
      return handleRouteError(res, error, "queue");
    }
  }
);

// POST /api/orders/:id/claim - Atomically claim an unassigned booking.
// TECHNICIAN (with a Technician row) claims for themselves; ADMIN with a
// Technician row may claim too, otherwise use PATCH /api/admin/orders/:id/assign-tech.
// 409 when the booking is already assigned or no longer claimable.
orderRouter.post(
  "/:id/claim",
  authenticate,
  requireRole("TECHNICIAN", "ADMIN"),
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const { id } = req.params;
      const myTech = await resolveTechnician(req);
      if (req.user!.role === "TECHNICIAN" && !myTech) {
        return res.status(403).json({
          success: false,
          message: "Technician profile not found. Please contact operations.",
        });
      }
      if (!myTech) {
        return res.status(400).json({
          success: false,
          message: "Admin accounts without a technician profile must assign via the admin assign flow.",
        });
      }
      if (!myTech.isActive) {
        return res.status(403).json({ success: false, message: "Technician profile is inactive." });
      }

      const booking = await prisma.booking.findFirst({
        where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] },
        select: { id: true, bookingNumber: true, status: true, assignedTechId: true },
      });
      if (!booking) {
        return res.status(404).json({ success: false, message: "Order not found" });
      }

      const now = new Date();
      // Atomic claim: only succeeds while still unassigned and active.
      // First try the BOOKING_CONFIRMED -> TECH_ASSIGNED transition, then
      // any other active status (status value preserved).
      let result = await prisma.booking.updateMany({
        where: { id: booking.id, assignedTechId: null, status: "BOOKING_CONFIRMED" },
        data: {
          assignedTechId: myTech.id,
          status: "TECH_ASSIGNED",
          lastActorId: req.user!.userId,
          lastActorRole: req.user!.role,
        },
      });
      const claimedFromConfirmed = result.count > 0;
      if (result.count === 0) {
        result = await prisma.booking.updateMany({
          where: {
            id: booking.id,
            assignedTechId: null,
            status: { notIn: ["CANCELLED", "PAYMENT_COMPLETED", "BOOKING_CONFIRMED"] },
          },
          data: {
            assignedTechId: myTech.id,
            lastActorId: req.user!.userId,
            lastActorRole: req.user!.role,
          },
        });
      }
      if (result.count === 0) {
        return res.status(409).json({
          success: false,
          message: "This job has already been assigned or is no longer available.",
        });
      }

      if (claimedFromConfirmed) {
        await prisma.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 1 },
          data: { isCompleted: true, isCurrent: false },
        });
        await prisma.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, stageIndex: 2 },
          data: {
            isCurrent: true,
            timestamp: now,
            actorId: req.user!.userId,
            actorRole: req.user!.role,
            metadata: { action: "claim" } as never,
          },
        });
      }

      await notifyOrder(booking.id,"customer");
      await writeAuditLog({
        actorId: req.user!.userId,
        actorRole: req.user!.role,
        action: "order.claim",
        entity: "Booking",
        entityId: booking.id,
        metadata: { technicianId: myTech.id },
      });

      const updated = await prisma.booking.findUnique({
        where: { id: booking.id },
        select: { id: true, bookingNumber: true, status: true, assignedTechId: true },
      });
      return res.json({
        success: true,
        message: "Job claimed successfully",
        booking: updated,
      });
    } catch (error) {
      return handleRouteError(res, error, "claim order");
    }
  }
);

// GET /api/orders/:id/track - 12-stage tracking (owner, assigned technician, or admin).
// Uniform 404 for not-found and not-owner so booking numbers cannot be probed.
orderRouter.get("/:id/track", authenticate, trackLimiter, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const notFound = () =>
      res.status(404).json({ success: false, message: "Order not found" });

    const booking = await prisma.booking.findFirst({
      where: {
        OR: [{ id }, { bookingNumber: id.toUpperCase() }],
      },
      include: {
        deviceModel: { include: { brand: true } },
        address: true,
        assignedTech: true,
        repairItems: { include: { repairService: true } },
        timelineEvents: { orderBy: { stageIndex: "asc" } },
      },
    });

    if (!booking) return notFound();

    if (req.user!.role === "TECHNICIAN") {
      const myTech = await resolveTechnician(req);
      if (!myTech) {
        return res.status(403).json({
          success: false,
          message: "Technician profile not found. Please contact operations.",
        });
      }
      if (booking.assignedTechId !== myTech.id) return notFound();
    } else if (req.user!.role !== "ADMIN" && booking.userId !== req.user!.userId) {
      return notFound();
    }

    const currentStage = booking.timelineEvents.find((t) => t.isCurrent) || booking.timelineEvents[0];
    const completedAndPaid = isCompletedAndPaid(booking);

    return res.json({
      success: true,
      order: {
        id: booking.id,
        bookingNumber: booking.bookingNumber,
        device: `${booking.deviceModel.brand.name} ${booking.deviceModel.name}`,
        totalAmount: booking.totalAmount,
        advancePaid: booking.advancePaid,
        amountDue: amountOutstanding(booking),
        ...(booking.userId === req.user!.userId
          ? await liveDetails(booking.id,booking.status).catch(()=>({})) : {}),
        paymentStatus: booking.paymentStatus,
        ...(booking.status === "DELIVERED_AND_VERIFIED" && booking.userId === req.user!.userId
          ? { paymentAcknowledged: Boolean(await prisma.auditLog.findFirst({
              where: { ...confirmationKey(booking), metadata: { path: ["amount"],
                equals: amountOutstanding(booking) } },
              select: { id: true },
            })) } : {}),
        status: booking.status,
        address: `${booking.address.addressLine1}, ${booking.address.city}`,
        timeSlot: booking.timeSlot,
        scheduledDate: booking.scheduledDate,
        problemNotes: booking.problemNotes,
        services: booking.repairItems.map((r) => r.repairService.title),
        updatedAt: booking.updatedAt,
        // Technician phone is never returned to customers.
        technician: booking.assignedTech
          ? {
              id: booking.assignedTech.id,
              name: booking.assignedTech.fullName,
              rating: booking.assignedTech.rating,
              vehicle: booking.assignedTech.vehicleType,
            }
          : null,
        currentStageIndex: currentStage?.stageIndex || 1,
        currentStageCode: currentStage?.stageCode || "BOOKING_CONFIRMED",
        timeline: booking.timelineEvents.map((t) => ({
          stageIndex: t.stageIndex,
          stageCode: t.stageCode,
          title: t.title,
          description: t.description,
          isCompleted: t.isCompleted,
          isCurrent: t.isCurrent,
          timestamp: t.timestamp,
        })),
        // Warranty exists only after completion + payment; fetch the
        // server-issued certificate from GET /api/orders/:id/warranty.
        ...(completedAndPaid
          ? {
              warrantyCertificate: {
                serial: warrantySerial(booking),
                title: "Fixilex repair warranty",
                coverage: booking.repairItems.map(i => `${i.repairService.title}: ${i.warrantyDays} days`).join(", "),
              },
            }
          : {}),
      },
      currentStage: {
        stageIndex: currentStage?.stageIndex || 1,
        stageCode: currentStage?.stageCode || "BOOKING_CONFIRMED",
        title: currentStage?.title || "Booking Confirmed",
        description: currentStage?.description || "Slot reserved.",
      },
    });
  } catch (error) {
    return handleRouteError(res, error, "track order");
  }
});

// GET /api/orders/:id/warranty - Server-issued warranty certificate.
// Owner or ADMIN only; only after the booking is completed and PAID.
orderRouter.get("/:id/warranty", authenticate, trackLimiter, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const booking = await prisma.booking.findFirst({
      where: { OR: [{ id }, { bookingNumber: id.toUpperCase() }] },
      include: {
        deviceModel: { include: { brand: true } },
        repairItems: { include: { repairService: true } },
      },
    });
    if (!booking || (req.user!.role !== "ADMIN" && booking.userId !== req.user!.userId)) {
      return res.status(404).json({ success: false, message: "Order not found" });
    }
    if (!isCompletedAndPaid(booking)) {
      return res.status(409).json({
        success: false,
        error: "Warranty is not available for this order yet",
        message: "Warranty is not available for this order yet",
      });
    }
    const issuedAt = booking.completedAt ?? booking.paymentConfirmedAt ?? booking.updatedAt;
    const items = booking.repairItems.map(item => ({
      title: item.repairService.title,
      price: item.priceAtBooking,
      durationDays: item.warrantyDays,
      expiresAt: new Date(issuedAt.getTime() + item.warrantyDays * 86400000),
    }));
    const [review] = await prisma.$queryRaw<{stars:number;feedback:string}[]>`
      SELECT stars,feedback FROM fixilex_ops.reviews WHERE booking=${booking.id}`;
    const uniform = items.length > 0 && items.every(i => i.durationDays === items[0].durationDays);
    return res.json({
      success: true,
      warranty: {
        serial: warrantySerial(booking),
        bookingNumber: booking.bookingNumber,
        issuedAt,
        invoiceNumber: "FX-" + booking.bookingNumber,
        total: booking.totalAmount,
        method: booking.paymentMethod,
        review: review ?? null,
        items,
        ...(uniform ? { expiresAt: items[0].expiresAt, durationDays: items[0].durationDays } : {}),
        deviceLabel: `${booking.deviceModel.brand.name} ${booking.deviceModel.name}`,

      },
    });
  } catch (error) {
    return handleRouteError(res, error, "warranty");
  }
});

function amountOutstanding(booking: { totalAmount: number; advancePaid: number }) {
  return Math.max(0, Math.round(booking.totalAmount * 100) - Math.round(booking.advancePaid * 100)) / 100;
}

const confirmationKey = (booking: { id: string; userId: string }) => ({
  actorId: booking.userId, actorRole: "CUSTOMER", action: "payment.confirm",
  entity: "Booking", entityId: booking.id,
});

orderRouter.post("/:id/confirm-payment", authenticate, requireRole("CUSTOMER"), trackLimiter,
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const { amount } = z.object({ amount: z.number().nonnegative() }).parse(req.body);
      const { id } = req.params;
      const booking = await prisma.booking.findFirst({
        where: { userId: req.user!.userId, OR: [{ id }, { bookingNumber: id.toUpperCase() }] },
      });
      if (!booking) return res.status(404).json({ success: false, message: "Order not found" });
      if (booking.status !== "DELIVERED_AND_VERIFIED" || !["PENDING", "PARTIAL"].includes(booking.paymentStatus) ||
          amount !== amountOutstanding(booking)) {
        return res.status(409).json({ success: false, message: "Refresh the order and check the amount due." });
      }
      const existing = await prisma.auditLog.findFirst({
        where: { ...confirmationKey(booking), metadata: { path: ["amount"], equals: amount } },
        select: { id: true },
      });
      if (existing) return res.json({ success: true });
      // Persist the owner's acknowledgement before returning success. Never rely on a staff flag.
      await prisma.auditLog.create({ data: { ...confirmationKey(booking), metadata: { amount } } });
      await notifyOrder(booking.id,"staff");
      return res.json({ success: true });
    } catch (error) {
      return handleRouteError(res, error, "confirm payment");
    }
  });

const advanceStageSchema = z.object({
  sealCode: z.string().trim().min(1).max(40).optional(),
  sealId: z.string().trim().min(1).max(40).optional(),
  checklistSummary: z.string().trim().min(1).max(500).optional(),
  checklist: z
    .union([z.string().trim().min(1).max(500), z.array(z.string().trim().min(1).max(120)).min(1).max(50)])
    .optional(),
  // Required to enter the final PAYMENT_COMPLETED / PAID stage.
  paymentAmount: z.number().min(0).max(1000000).optional(),
  paymentMethod: z.enum(["CASH", "UPI", "CARD"]).optional(),
});

// Stage evidence requirements (next stage -> required field):
//  PICKUP_INSPECTION: checklist/checklistSummary
//  DEVICE_SEALED: sealId/sealCode
//  DELIVERED_AND_VERIFIED: checklist/checklistSummary
//  PAYMENT_COMPLETED: paymentAmount + paymentMethod + owner acknowledgement
const CHECKLIST_REQUIRED_STAGES = new Set(["PICKUP_INSPECTION", "DELIVERED_AND_VERIFIED"]);
const SEAL_REQUIRED_STAGES = new Set(["DEVICE_SEALED"]);

// POST /api/orders/:id/advance-stage (assigned Technician / Admin only)
orderRouter.post(
  "/:id/advance-stage",
  authenticate,
  requireRole("TECHNICIAN", "ADMIN"),
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const { id } = req.params;
      const body = advanceStageSchema.parse(req.body ?? {});

      const booking = await prisma.booking.findFirst({
        where: {
          OR: [{ id }, { bookingNumber: id.toUpperCase() }],
        },
        include: {
          timelineEvents: { orderBy: { stageIndex: "asc" } },
        },
      });

      if (!booking) {
        return res.status(404).json({ success: false, message: "Order not found" });
      }

      let myTech: Awaited<ReturnType<typeof resolveTechnician>> = null;
      if (req.user!.role === "TECHNICIAN") {
        myTech = await resolveTechnician(req);
        if (!myTech) {
          return res.status(403).json({
            success: false,
            message: "Technician profile not found. Please contact operations.",
          });
        }
        if (!booking.assignedTechId) {
          return res.status(409).json({
            success: false,
            message: "Claim this job before advancing it.",
          });
        }
        if (booking.assignedTechId !== myTech.id) {
          return res.status(403).json({
            success: false,
            message: "Order is assigned to another technician",
          });
        }
      }

      if (booking.status === "CANCELLED") {
        return res.status(409).json({ success: false, message: "Cannot advance a cancelled order" });
      }
      if (booking.status === "PAYMENT_COMPLETED") {
        return res.json({
          success: true,
          message: "Order is already at final completed stage",
          stageIndex: 12,
        });
      }

      const sealCode = body.sealId || body.sealCode || "";
      const checklistSummary =
        body.checklistSummary ||
        (Array.isArray(body.checklist) ? body.checklist.join("; ") : body.checklist || "");

      const currentEvent = booking.timelineEvents.find((e) => e.isCurrent);
      if (!currentEvent) {
        return res.status(409).json({
          success: false,
          message: "Order timeline is inconsistent. Please contact operations.",
        });
      }

      // Normal path advances to the next stage. If the current stage is
      // already 12 but incomplete (e.g. set by admin), completing it is
      // the final transition and still needs payment evidence.
      const nextEvent =
        currentEvent.stageIndex >= 12
          ? currentEvent
          : booking.timelineEvents.find((e) => e.stageIndex === currentEvent.stageIndex + 1);
      if (!nextEvent) {
        return res.status(409).json({
          success: false,
          message: "Order timeline is inconsistent. Please contact operations.",
        });
      }
      const nextIndex = nextEvent.stageIndex;
      const isFinalStage = nextIndex >= 12 || nextEvent.stageCode === "PAYMENT_COMPLETED";

      if (SEAL_REQUIRED_STAGES.has(nextEvent.stageCode) && !sealCode) {
        return res.status(400).json({
          success: false,
          message: "A seal ID is required for this stage.",
        });
      }
      if (CHECKLIST_REQUIRED_STAGES.has(nextEvent.stageCode) && !checklistSummary) {
        return res.status(400).json({
          success: false,
          message: "A checklist summary is required for this stage.",
        });
      }

      let paymentAmount: number | null = null;
      let confirmationId: string | undefined;
      if (isFinalStage) {
        if (
          body.paymentAmount === undefined ||
          !body.paymentMethod
        ) {
          return res.status(400).json({
            success: false,
            message:
              "Payment amount and method are required to complete payment.",
          });
        }
        paymentAmount = body.paymentAmount;
        const amountDue = amountOutstanding(booking);
        if (!["PENDING", "PARTIAL"].includes(booking.paymentStatus) || paymentAmount !== amountDue) {
          return res.status(400).json({ success: false, message: "Payment must equal the amount due." });
        }
        const confirmation = await prisma.auditLog.findFirst({
          where: { ...confirmationKey(booking), metadata: { path: ["amount"], equals: paymentAmount } },
          select: { id: true },
        });
        if (!confirmation) {
          return res.status(409).json({ success: false,
            message: "Ask the customer to confirm payment and handover on their tracking screen first." });
        }
        confirmationId = confirmation.id;
      }

      const verificationParts = [
        sealCode ? `Seal ${sealCode}` : "",
        checklistSummary || "",
      ].filter(Boolean);
      const updatedDesc =
        verificationParts.length > 0
          ? `${nextEvent.description} (${verificationParts.join(" • ")})`
          : nextEvent.description;
      const now = new Date();
      const actorId = req.user!.userId;
      const actorRole = req.user!.role;

      const outcome = await prisma.$transaction(async (tx) => {
        // Conditional transition: status must still be what we read, and
        // (for technicians) the job must still be assigned to the caller.
        // This makes concurrent advance/cancel lose with 409 instead of
        // resurrecting or double-counting.
        const result = await tx.booking.updateMany({
          where: {
            id: booking.id,
            status: booking.status,
            paymentStatus: booking.paymentStatus,
            advancePaid: booking.advancePaid,
            ...(req.user!.role === "TECHNICIAN" ? { assignedTechId: myTech!.id } : {}),
          },
          data: {
            status: nextEvent.stageCode,
            lastActorId: actorId,
            lastActorRole: actorRole,
            ...(isFinalStage
              ? {
                  paymentStatus: "PAID",
                  paymentMethod: body.paymentMethod,
                  paymentAmount,
                  paymentConfirmedAt: now,
                  completedAt: now,
                  advancePaid: Math.min(
                    booking.totalAmount,
                    booking.advancePaid + (paymentAmount ?? 0)
                  ),
                }
              : {}),
          },
        });
        if (result.count === 0) return null;

        await tx.orderTimelineEvent.updateMany({
          where: { bookingId: booking.id, isCurrent: true, id: { not: nextEvent.id } },
          data: { isCompleted: true, isCurrent: false },
        });

        const nextRow = await tx.orderTimelineEvent.update({
          where: { id: nextEvent.id },
          data: {
            isCompleted: isFinalStage,
            isCurrent: true,
            description: updatedDesc,
            timestamp: now,
            actorId,
            actorRole,
            metadata: {
              ...(sealCode ? { sealCode } : {}),
              ...(checklistSummary ? { checklistSummary } : {}),
              ...(isFinalStage
                ? {
                    paymentAmount,
                    paymentMethod: body.paymentMethod,
                    customerConfirmationId: confirmationId,
                  }
                : {}),
            } as never,
          },
        });

        // totalJobs increments exactly once: only on the first transition
        // into PAYMENT_COMPLETED, which the conditional update above
        // guarantees happens for a single caller.
        if (isFinalStage && booking.assignedTechId && booking.status !== "PAYMENT_COMPLETED") {
          await tx.technician.update({
            where: { id: booking.assignedTechId },
            data: { totalJobs: { increment: 1 } },
          });
        }

        return nextRow;
      });

      if (!outcome) {
        return res.status(409).json({
          success: false,
          message: "Order changed just now. Please refresh and try again.",
        });
      }

      await notifyOrder(booking.id,"customer");
      await writeAuditLog({
        actorId,
        actorRole,
        action: isFinalStage ? "order.advance.paid" : "order.advance",
        entity: "Booking",
        entityId: booking.id,
        metadata: {
          fromStatus: booking.status,
          toStatus: nextEvent.stageCode,
          ...(isFinalStage
            ? { paymentAmount, paymentMethod: body.paymentMethod }
            : {}),
        },
      });

      return res.json({
        success: true,
        message: `Advanced to stage ${nextIndex}: ${outcome.title}`,
        newStageIndex: nextIndex,
        stageTitle: outcome.title,
        advancedStage: outcome,
      });
    } catch (error) {
      return handleRouteError(res, error, "advance stage");
    }
  }
);
