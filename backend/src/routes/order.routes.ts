import { Router, Request, Response } from "express";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, requireRole } from "../middleware/auth.js";
import { z } from "zod";

export const orderRouter = Router();

// GET /api/orders/queue - Live technician dispatch queue (TECHNICIAN / ADMIN only)
orderRouter.get(
  "/queue",
  authenticate,
  requireRole("TECHNICIAN", "ADMIN"),
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const filter = typeof req.query.filter === "string" ? req.query.filter.trim() : "active";
      const myTech = await prisma.technician.findUnique({
        where: { phoneNumber: req.user!.phoneNumber },
      });

      const statusClause =
        filter === "completed"
          ? { status: "PAYMENT_COMPLETED" }
          : { status: { notIn: ["CANCELLED", "PAYMENT_COMPLETED"] } };

      const whereClause =
        req.user!.role === "TECHNICIAN" && myTech
          ? {
              ...statusClause,
              OR: [{ assignedTechId: myTech.id }, { assignedTechId: null }],
            }
          : statusClause;

      const [bookings, topTech] = await Promise.all([
        prisma.booking.findMany({
          where: whereClause,
          orderBy: { createdAt: "desc" },
          take: 35,
          include: {
            user: true,
            deviceModel: { include: { brand: true } },
            address: true,
            assignedTech: true,
            repairItems: { include: { repairService: true } },
            timelineEvents: { orderBy: { stageIndex: "asc" } },
          },
        }),
        prisma.technician.findFirst({
          where: { isActive: true },
          orderBy: { rating: "desc" },
        }),
      ]);

      const activeTech = myTech || topTech;

    const jobs = bookings.map((b) => {
      const currentEvent =
        b.timelineEvents.find((t) => t.isCurrent) || b.timelineEvents[0];
      const stageIdx = currentEvent?.stageIndex ?? 1;
      const nextEvent = b.timelineEvents.find(
        (t) => t.stageIndex === stageIdx + 1
      );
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
        latitude: b.address.latitude,
        longitude: b.address.longitude,
        scheduledDate: b.scheduledDate,
        timeSlot: b.timeSlot,
        problemNotes: b.problemNotes,
        deviceImages,
        services: b.repairItems.map((r) => r.repairService.title),
        totalAmount: b.totalAmount,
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
              phone: b.assignedTech.phoneNumber,
              rating: b.assignedTech.rating,
              vehicle: b.assignedTech.vehicleType,
            }
          : null,
      };
    });

    return res.json({
      success: true,
      count: jobs.length,
      technicianSummary: activeTech
        ? {
            id: activeTech.id,
            name: activeTech.fullName,
            phone: activeTech.phoneNumber,
            rating: activeTech.rating,
            totalJobs: activeTech.totalJobs,
            vehicle: activeTech.vehicleType || "KaptonLab Express Unit",
          }
        : null,
      jobs,
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

// GET /api/orders/:id/track - Fetch live 12-stage tracking timeline (owner, technician, or admin)
orderRouter.get("/:id/track", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;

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

    if (!booking) {
      return res.status(404).json({ success: false, message: "Order not found in database" });
    }
    const isStaff = req.user!.role === "ADMIN" || req.user!.role === "TECHNICIAN";
    if (!isStaff && booking.userId !== req.user!.userId) {
      return res.status(403).json({ success: false, message: "Access denied for this order" });
    }
    if (req.user!.role === "TECHNICIAN" && booking.assignedTechId) {
      const myTech = await prisma.technician.findUnique({
        where: { phoneNumber: req.user!.phoneNumber },
      });
      if (myTech && booking.assignedTechId !== myTech.id) {
        return res.status(403).json({ success: false, message: "Order is assigned to another technician" });
      }
    }

    const currentStage = booking.timelineEvents.find((t) => t.isCurrent) || booking.timelineEvents[0];
    const warrantyDays =
      booking.repairItems.length > 0
        ? Math.max(...booking.repairItems.map((r) => r.warrantyDays))
        : 180;

    return res.json({
      success: true,
      order: {
        id: booking.id,
        bookingNumber: booking.bookingNumber,
        device: `${booking.deviceModel.brand.name} ${booking.deviceModel.name}`,
        totalAmount: booking.totalAmount,
        advancePaid: booking.advancePaid,
        paymentStatus: booking.paymentStatus,
        status: booking.status,
        address: `${booking.address.addressLine1}, ${booking.address.city}`,
        timeSlot: booking.timeSlot,
        scheduledDate: booking.scheduledDate,
        problemNotes: booking.problemNotes,
        services: booking.repairItems.map((r) => r.repairService.title),
        updatedAt: booking.updatedAt,
        technician: booking.assignedTech
          ? {
              id: booking.assignedTech.id,
              name: booking.assignedTech.fullName,
              phone: booking.assignedTech.phoneNumber,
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
        warrantyCertificate: {
          durationDays: warrantyDays,
          title: `${warrantyDays}-Day KaptonLab ${warrantyDays >= 180 ? "Diamond" : "Care"} Warranty`,
          coverage: "All replaced panels, batteries, and charging boards.",
        },
      },
      currentStage: {
        stageIndex: currentStage?.stageIndex || 1,
        stageCode: currentStage?.stageCode || "BOOKING_CONFIRMED",
        title: currentStage?.title || "Booking Confirmed",
        description: currentStage?.description || "Slot reserved.",
      },
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const advanceStageSchema = z.object({
  sealCode: z.string().trim().max(40).optional(),
  checklistSummary: z.string().trim().max(200).optional(),
});

// POST /api/orders/:id/advance-stage (Technician / Admin milestone progression)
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
      return res.status(404).json({ success: false, message: "Order not found in database" });
    }
    if (req.user!.role === "TECHNICIAN" && booking.assignedTechId) {
      const myTech = await prisma.technician.findUnique({
        where: { phoneNumber: req.user!.phoneNumber },
      });
      if (myTech && booking.assignedTechId !== myTech.id) {
        return res.status(403).json({ success: false, message: "Order is assigned to another technician" });
      }
    }
    if (booking.status === "CANCELLED") {
      return res.status(400).json({ success: false, message: "Cannot advance a cancelled order" });
    }

    const sealCode = body.sealCode || "";
    const checklistSummary = body.checklistSummary || "";

    const currentEvent = booking.timelineEvents.find((e) => e.isCurrent);
    if (!currentEvent || (currentEvent.stageIndex >= 12 && currentEvent.isCompleted)) {
      return res.json({ success: true, message: "Order is already at final completed stage", stageIndex: 12 });
    }

    const nextIndex = currentEvent.stageIndex + 1;
    const nextEvent = booking.timelineEvents.find((e) => e.stageIndex === nextIndex);

    if (!nextEvent) {
      await prisma.$transaction([
        prisma.orderTimelineEvent.update({
          where: { id: currentEvent.id },
          data: { isCompleted: true, isCurrent: true },
        }),
        prisma.booking.update({
          where: { id: booking.id },
          data: { status: "PAYMENT_COMPLETED", paymentStatus: "PAID" },
        }),
      ]);
      return res.json({ success: true, message: "Order is already at final completed stage", stageIndex: 12 });
    }

    const verificationParts = [
      sealCode ? `Seal ${sealCode}` : "",
      checklistSummary || "",
    ].filter(Boolean);
    const updatedDesc =
      verificationParts.length > 0
        ? `${nextEvent.description} (${verificationParts.join(" • ")})`
        : nextEvent.description;
    const isFinalStage = nextIndex >= 12 || nextEvent.stageCode === "PAYMENT_COMPLETED";

    const updatedNextEvent = await prisma.$transaction(async (tx) => {
      await tx.orderTimelineEvent.updateMany({
        where: { bookingId: booking.id, isCurrent: true },
        data: { isCompleted: true, isCurrent: false },
      });

      const nextRow = await tx.orderTimelineEvent.update({
        where: { id: nextEvent.id },
        data: {
          isCompleted: isFinalStage,
          isCurrent: true,
          description: updatedDesc,
          timestamp: new Date(),
        },
      });

      await tx.booking.update({
        where: { id: booking.id },
        data: {
          status: nextEvent.stageCode,
          ...(isFinalStage ? { paymentStatus: "PAID" } : {}),
        },
      });

      if (isFinalStage && booking.assignedTechId) {
        await tx.technician.update({
          where: { id: booking.assignedTechId },
          data: { totalJobs: { increment: 1 } },
        });
      }

      return nextRow;
    });

    return res.json({
      success: true,
      message: `Advanced to stage ${nextIndex}: ${updatedNextEvent.title}`,
      newStageIndex: nextIndex,
      stageTitle: updatedNextEvent.title,
      advancedStage: updatedNextEvent,
    });
  } catch (error: any) {
    if (error?.name === "ZodError" || Array.isArray(error?.errors)) {
      return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
    }
    return res.status(500).json({ success: false, message: error.message });
  }
});
