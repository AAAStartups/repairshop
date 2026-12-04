import crypto from "node:crypto";
import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest } from "../middleware/auth.js";
import { rateLimit } from "../middleware/rateLimit.js";

export const bookingRouter = Router();

const createBookingSchema = z.object({
  deviceModelId: z.string().min(1, "Device model is required"),
  repairServiceIds: z.array(z.string().min(1)).min(1, "At least one repair service must be selected").max(15),
  partTier: z.enum(["OEM", "COMPATIBLE"]).optional().default("OEM"),
  problemNotes: z.string().max(1000).nullish(),
  deviceImages: z
    .array(z.string().url().refine((u) => u.startsWith("https://"), "Only HTTPS image URLs allowed"))
    .max(6)
    .nullish(),
  scheduledDate: z.string().min(1, "Scheduled date is required"),
  timeSlot: z.string().min(1, "Time slot is required").max(80),
  address: z.object({
    label: z.string().trim().min(1).max(30).default("Home"),
    addressLine1: z.string().trim().min(3, "Address is required").max(200),
    addressLine2: z.string().trim().max(200).nullish(),
    city: z.string().trim().min(2).max(60).default("Bengaluru"),
    state: z.string().trim().min(2).max(60).default("Karnataka"),
    postalCode: z.string().trim().min(4).max(10),
    latitude: z.number().min(-90).max(90).nullish(),
    longitude: z.number().min(-180).max(180).nullish(),
  }),
});

const TIER_ELIGIBLE_CATEGORIES = new Set([
  "SCREEN",
  "BATTERY",
  "CHARGING",
  "CAMERA",
  "BACK_GLASS",
]);

const LOCKED_CUSTOMER_MUTATION_STATUSES = new Set([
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
]);

function computeTierPriceAndWarranty(
  basePrice: number,
  baseWarrantyDays: number,
  category: string,
  tier: "OEM" | "COMPATIBLE"
) {
  if (
    tier === "COMPATIBLE" &&
    basePrice > 0 &&
    TIER_ELIGIBLE_CATEGORIES.has(category.toUpperCase())
  ) {
    return {
      price: Math.round(basePrice * 0.78),
      warrantyDays: 90,
    };
  }
  return {
    price: basePrice,
    warrantyDays: baseWarrantyDays,
  };
}

function generateBookingNumber(): string {
  const hex = crypto.randomBytes(3).toString("hex").toUpperCase();
  return `QF-2026-${hex}`;
}

const bookingCreateLimiter = rateLimit({ prefix: "booking_create_ip", max: 20, windowMs: 10 * 60 * 1000 });

// POST /api/bookings - Create new authenticated booking atomically
bookingRouter.post("/", authenticate, bookingCreateLimiter, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createBookingSchema.parse(req.body);
    const userId = req.user!.userId;
    const parsedDate = new Date(data.scheduledDate);
    if (Number.isNaN(parsedDate.getTime())) {
      return res.status(400).json({ success: false, message: "Invalid scheduledDate format" });
    }
    if (parsedDate.getTime() < Date.now() - 24 * 60 * 60 * 1000) {
      return res.status(400).json({ success: false, message: "Scheduled pickup date cannot be in the past" });
    }

    const uniqueRepairIds = Array.from(new Set(data.repairServiceIds));

    // Verify active device & brand
    const device = await prisma.deviceModel.findFirst({
      where: {
        id: data.deviceModelId,
        isActive: true,
        brand: { isActive: true },
      },
      include: { brand: true },
    });
    if (!device) {
      return res.status(404).json({ success: false, message: "Active device model not found" });
    }

    // Verify all requested repair services are active and belong to this model
    const repairs = await prisma.repairService.findMany({
      where: {
        id: { in: uniqueRepairIds },
        modelId: device.id,
        isActive: true,
      },
    });
    if (repairs.length !== uniqueRepairIds.length) {
      return res.status(400).json({
        success: false,
        message: "One or more selected repair services are invalid or inactive",
      });
    }

    const pricedRepairs = repairs.map((r) => {
      const resolved = computeTierPriceAndWarranty(
        r.price,
        r.warrantyDays,
        r.category,
        data.partTier
      );
      return {
        repair: r,
        priceAtBooking: resolved.price,
        warrantyDays: resolved.warrantyDays,
      };
    });

    const totalAmount = pricedRepairs.reduce((acc, curr) => acc + curr.priceAtBooking, 0);
    const tierNote =
      data.partTier === "COMPATIBLE"
        ? "Grade-A Compatible Parts (90-Day Warranty)"
        : "OEM Original Parts (180-Day Warranty)";
    const combinedNotes = [data.problemNotes?.trim(), tierNote]
      .filter((p) => p && p.length > 0)
      .join(" | ");

    const technician = await prisma.technician.findFirst({
      where: { isActive: true },
      orderBy: { rating: "desc" },
    });

    // Transactional booking + address + repair items + 12 timeline stages with collision retry
    let createdBooking: any = null;
    for (let attempt = 0; attempt < 3; attempt++) {
      const bookingNumber = generateBookingNumber();
      try {
        createdBooking = await prisma.$transaction(async (tx) => {
          const address = await tx.address.create({
            data: {
              userId,
              label: data.address.label,
              addressLine1: data.address.addressLine1,
              addressLine2: data.address.addressLine2 ?? null,
              city: data.address.city,
              state: data.address.state,
              postalCode: data.address.postalCode,
              latitude: data.address.latitude ?? null,
              longitude: data.address.longitude ?? null,
            },
          });

          const hasTech = Boolean(technician);
          const stages = [
            { stageIndex: 1, stageCode: "BOOKING_CONFIRMED", title: "Booking Confirmed", description: "Your doorstep pickup order has been scheduled.", isCompleted: hasTech, isCurrent: !hasTech },
            { stageIndex: 2, stageCode: "TECH_ASSIGNED", title: "Technician Assigned", description: `${technician?.fullName || "KaptonLab Certified Technician"} has been assigned to your service ticket.`, isCompleted: false, isCurrent: hasTech },
            { stageIndex: 3, stageCode: "EN_ROUTE_TO_PICKUP", title: "En Route for Pickup", description: "Technician is on the way to your doorstep with ESD toolkits.", isCompleted: false, isCurrent: false },
            { stageIndex: 4, stageCode: "PICKUP_INSPECTION", title: "Doorstep 42-Point Inspection", description: "Initial hardware health checklist and photographic documentation.", isCompleted: false, isCurrent: false },
            { stageIndex: 5, stageCode: "DEVICE_SEALED", title: "Device Sealed in Pouch", description: "Tamper-proof security barcode bag sealed in your presence.", isCompleted: false, isCurrent: false },
            { stageIndex: 6, stageCode: "IN_TRANSIT_TO_LAB", title: "In Transit to Cleanroom Lab", description: "Secure transport with GPS monitoring to our central facility.", isCompleted: false, isCurrent: false },
            { stageIndex: 7, stageCode: "LAB_DIAGNOSTICS", title: "Class-100 Cleanroom Diagnostics", description: "Thermal camera & micro-soldering short-circuit analysis.", isCompleted: false, isCurrent: false },
            { stageIndex: 8, stageCode: "REPAIR_IN_PROGRESS", title: "OEM Parts Replacement", description: "Precision factory adhesive curing and component install.", isCompleted: false, isCurrent: false },
            { stageIndex: 9, stageCode: "QC_TESTING", title: "Quality Assurance Calibration", description: "Display colorimeter, battery cycle and waterproofing test.", isCompleted: false, isCurrent: false },
            { stageIndex: 10, stageCode: "DISPATCHED_FOR_RETURN", title: "Dispatched for Return", description: "Repaired device packaged and assigned to courier.", isCompleted: false, isCurrent: false },
            { stageIndex: 11, stageCode: "DELIVERED_AND_VERIFIED", title: "Doorstep Return & Demo", description: "Customer testing and satisfaction verification.", isCompleted: false, isCurrent: false },
            { stageIndex: 12, stageCode: "PAYMENT_COMPLETED", title: "Post-Service Payment & Warranty", description: "Zero advance payment fulfilled. Warranty issued.", isCompleted: false, isCurrent: false },
          ];

          return tx.booking.create({
            data: {
              bookingNumber,
              userId,
              deviceModelId: device.id,
              addressId: address.id,
              scheduledDate: parsedDate,
              timeSlot: data.timeSlot,
              problemNotes: combinedNotes || null,
              deviceImagesJson: data.deviceImages ? JSON.stringify(data.deviceImages) : null,
              totalAmount,
              advancePaid: 0.0,
              status: hasTech ? "TECH_ASSIGNED" : "BOOKING_CONFIRMED",
              paymentStatus: "PENDING",
              assignedTechId: technician?.id || null,
              repairItems: {
                create: pricedRepairs.map((item) => ({
                  repairServiceId: item.repair.id,
                  priceAtBooking: item.priceAtBooking,
                  warrantyDays: item.warrantyDays,
                })),
              },
              timelineEvents: {
                create: stages,
              },
            },
            include: {
              deviceModel: { include: { brand: true } },
              address: true,
              assignedTech: true,
              repairItems: { include: { repairService: true } },
            },
          });
        });
        break;
      } catch (err: any) {
        if (err?.code === "P2002" && attempt < 2) continue;
        throw err;
      }
    }

    return res.status(201).json({
      success: true,
      message: "Booking created successfully",
      booking: {
        id: createdBooking.id,
        bookingNumber: createdBooking.bookingNumber,
        device: `${createdBooking.deviceModel.brand.name} ${createdBooking.deviceModel.name}`,
        totalAmount: createdBooking.totalAmount,
        advancePaid: createdBooking.advancePaid,
        status: createdBooking.status,
        scheduledDate: createdBooking.scheduledDate,
        timeSlot: createdBooking.timeSlot,
        address: `${createdBooking.address.addressLine1}, ${createdBooking.address.city} - ${createdBooking.address.postalCode}`,
        technician: createdBooking.assignedTech
          ? {
              name: createdBooking.assignedTech.fullName,
              phone: createdBooking.assignedTech.phoneNumber,
              rating: createdBooking.assignedTech.rating,
              vehicle: createdBooking.assignedTech.vehicleType,
            }
          : null,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// GET /api/bookings - List all bookings of authenticated user
bookingRouter.get("/", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const userId = req.user!.userId;
    const bookings = await prisma.booking.findMany({
      where: { userId },
      orderBy: { createdAt: "desc" },
      include: {
        deviceModel: { include: { brand: true } },
        address: true,
        assignedTech: true,
        repairItems: { include: { repairService: true } },
        timelineEvents: { orderBy: { stageIndex: "asc" } },
      },
    });

    return res.json({
      success: true,
      count: bookings.length,
      bookings: bookings.map((b) => ({
        id: b.id,
        bookingNumber: b.bookingNumber,
        brand: b.deviceModel.brand.name,
        deviceModel: b.deviceModel.name,
        status: b.status,
        scheduledDate: b.scheduledDate,
        timeSlot: b.timeSlot,
        address: `${b.address.addressLine1}, ${b.address.city} - ${b.address.postalCode}`,
        totalAmount: b.totalAmount,
        advancePaid: b.advancePaid,
        paymentStatus: b.paymentStatus,
        services: b.repairItems.map((r) => r.repairService.title),
        currentStage:
          b.status.toUpperCase() === "CANCELLED"
            ? "Cancelled"
            : b.timelineEvents.find((e) => e.isCurrent)?.title || "In Progress",
        technician: b.assignedTech ? { name: b.assignedTech.fullName, rating: b.assignedTech.rating } : null,
      })),
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const rescheduleSchema = z.object({
  scheduledDate: z.string().min(1, "New pickup date is required"),
  timeSlot: z.string().min(1, "New time slot is required").max(80),
});

// PATCH /api/bookings/:id/reschedule
bookingRouter.patch("/:id/reschedule", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = rescheduleSchema.parse(req.body);
    const parsedDate = new Date(data.scheduledDate);
    if (Number.isNaN(parsedDate.getTime())) {
      return res.status(400).json({ success: false, message: "Invalid scheduledDate format" });
    }
    if (parsedDate.getTime() < Date.now() - 24 * 60 * 60 * 1000) {
      return res.status(400).json({ success: false, message: "New pickup date cannot be in the past" });
    }
    const { id } = req.params;
    const booking = await prisma.booking.findFirst({
      where: {
        userId: req.user!.userId,
        OR: [{ id }, { bookingNumber: id.toUpperCase() }],
      },
    });

    if (!booking) {
      return res.status(404).json({ success: false, message: "Booking not found" });
    }
    if (LOCKED_CUSTOMER_MUTATION_STATUSES.has(booking.status.toUpperCase())) {
      return res.status(400).json({
        success: false,
        message: "Bookings in transit, in lab repair, completed, or cancelled cannot be rescheduled",
      });
    }

    const updated = await prisma.booking.update({
      where: { id: booking.id },
      data: {
        scheduledDate: parsedDate,
        timeSlot: data.timeSlot,
      },
    });

    return res.json({
      success: true,
      message: "Pickup slot updated cleanly.",
      booking: {
        id: updated.id,
        bookingNumber: updated.bookingNumber,
        scheduledDate: updated.scheduledDate,
        timeSlot: updated.timeSlot,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// PATCH /api/bookings/:id/cancel
bookingRouter.patch("/:id/cancel", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const { id } = req.params;
    const booking = await prisma.booking.findFirst({
      where: {
        userId: req.user!.userId,
        OR: [{ id }, { bookingNumber: id.toUpperCase() }],
      },
    });

    if (!booking) {
      return res.status(404).json({ success: false, message: "Booking not found" });
    }
    const upper = booking.status.toUpperCase();
    if (upper === "CANCELLED") {
      return res.json({ success: true, message: "Booking is already cancelled" });
    }
    if (LOCKED_CUSTOMER_MUTATION_STATUSES.has(upper)) {
      return res.status(400).json({
        success: false,
        message: "Bookings sealed for lab repair or completed cannot be cancelled by customer; please contact support.",
      });
    }

    await prisma.$transaction([
      prisma.booking.update({
        where: { id: booking.id },
        data: { status: "CANCELLED" },
      }),
      prisma.orderTimelineEvent.updateMany({
        where: { bookingId: booking.id, isCurrent: true },
        data: { isCurrent: false },
      }),
    ]);

    return res.json({
      success: true,
      message: "Booking cancelled cleanly.",
      bookingNumber: booking.bookingNumber,
    });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});
