import { notifyOrder } from "./operations.js";
import crypto from "node:crypto";
import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest } from "../middleware/auth.js";
import { rateLimit } from "../middleware/rateLimit.js";
import { writeAuditLog } from "../lib/audit.js";

export const bookingRouter = Router();

const MAX_ACTIVE_BOOKINGS_PER_USER = 3;
const MAX_DEVICE_IMAGES = 5;
const MAX_IMAGE_URL_LENGTH = 512;
const ACTIVE_STATUSES_EXCLUDED = ["CANCELLED", "PAYMENT_COMPLETED"];
// e.g. "10:00 AM - 12:00 PM" or "10:00-12:00"
const TIME_SLOT_PATTERN =
  /^(0?[1-9]|1[0-2]):[0-5]\d\s?(AM|PM)\s*-\s*(0?[1-9]|1[0-2]):[0-5]\d\s?(AM|PM)$|^([01]\d|2[0-3]):[0-5]\d\s*-\s*([01]\d|2[0-3]):[0-5]\d$/i;
const CLIENT_REQUEST_ID_PATTERN = /^[A-Za-z0-9._:-]{8,128}$/;

const createBookingSchema = z.object({
  deviceModelId: z.string().min(1, "Device model is required").max(100),
  repairServiceIds: z.array(z.string().min(1).max(100)).min(1, "At least one repair service must be selected").max(15),
  partTier: z.enum(["OEM", "COMPATIBLE"]).optional().default("OEM"),
  problemNotes: z.string().max(1000).nullish(),
  // Only URLs previously issued by our own storage endpoint are accepted
  // (host + path allowlist enforced in isAllowedStorageUrl). Prefer
  // deviceImageUploadIds, which are ownership-checked against Upload rows.
  deviceImages: z
    .array(z.string().max(MAX_IMAGE_URL_LENGTH).url("Invalid image URL"))
    .max(MAX_DEVICE_IMAGES)
    .nullish(),
  deviceImageUploadIds: z.array(z.string().min(1).max(100)).max(MAX_DEVICE_IMAGES).nullish(),
  clientRequestId: z
    .string()
    .regex(CLIENT_REQUEST_ID_PATTERN, "Invalid clientRequestId")
    .nullish(),
  scheduledDate: z.string().min(1, "Scheduled date is required").max(40),
  timeSlot: z
    .string()
    .trim()
    .regex(TIME_SLOT_PATTERN, "Time slot must look like '10:00 AM - 12:00 PM'"),
  address: z.object({
    label: z.string().trim().min(1).max(30).default("Home"),
    addressLine1: z.string().trim().min(3, "Address is required").max(200),
    addressLine2: z.string().trim().max(200).nullish(),
    city: z.string().trim().min(2).max(60).default("Bengaluru"),
    state: z.string().trim().min(2).max(60).default("Karnataka"),
    postalCode: z
      .string()
      .trim()
      .regex(/^\d{6}$/, "Enter a valid 6-digit PIN code"),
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

function handleRouteError(res: Response, error: unknown, context: string) {
  if (error instanceof z.ZodError) {
    return res
      .status(400)
      .json({ success: false, message: error.issues[0]?.message || "Invalid request" });
  }
  console.error(`[booking] ${context} failed`, error);
  return res
    .status(500)
    .json({ success: false, message: "Something went wrong. Please try again." });
}

/** Only accept image URLs issued by our storage providers/paths. */
function isAllowedStorageUrl(raw: string): boolean {
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return false;
  }
  if (url.protocol !== "https:") return false;
  const host = url.hostname.toLowerCase();
  const extraHosts = (process.env.STORAGE_ALLOWED_HOSTS || "")
    .split(",")
    .map((h) => h.trim().toLowerCase())
    .filter(Boolean);
  if (extraHosts.includes(host)) return true;
  if (host === "res.cloudinary.com") {
    return /^\/[^/]+\/image\/(upload|authenticated)\//.test(url.pathname) &&
      /\/(fixilex_devices|quickfix_devices)\//.test(url.pathname);
  }
  let supabaseHost = "";
  try {
    supabaseHost = process.env.SUPABASE_URL ? new URL(process.env.SUPABASE_URL).hostname.toLowerCase() : "";
  } catch {
    supabaseHost = "";
  }
  if ((supabaseHost && host === supabaseHost) || host.endsWith(".supabase.co")) {
    return /^\/storage\/v1\/object\/(public|sign)\/device-photos\//.test(url.pathname);
  }
  return false;
}

function validateScheduledDate(value: string): { date: Date } | { error: string } {
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return { error: "Invalid scheduledDate format" };
  const startOfTodayUtc = new Date();
  startOfTodayUtc.setUTCHours(0, 0, 0, 0);
  if (parsed.getTime() < startOfTodayUtc.getTime()) {
    return { error: "Scheduled pickup date cannot be in the past" };
  }
  if (parsed.getTime() > Date.now() + 30 * 24 * 60 * 60 * 1000) {
    return { error: "Scheduled pickup date must be within the next 30 days" };
  }
  return { date: parsed };
}

function isServiceAreaCity(city: string): boolean {
  const configured = (process.env.SERVICE_AREA_CITIES || "Bengaluru,Bangalore")
    .split(",")
    .map((c) => c.trim().toLowerCase())
    .filter(Boolean);
  return configured.includes(city.trim().toLowerCase());
}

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
  // 40 bits of entropy (was 24) to blunt booking-number enumeration.
  const hex = crypto.randomBytes(5).toString("hex").toUpperCase();
  return `QF-2026-${hex}`;
}

function formatCreatedBooking(createdBooking: any) {
  return {
    id: createdBooking.id,
    bookingNumber: createdBooking.bookingNumber,
    device: `${createdBooking.deviceModel.brand.name} ${createdBooking.deviceModel.name}`,
    totalAmount: createdBooking.totalAmount,
    advancePaid: createdBooking.advancePaid,
    status: createdBooking.status,
    scheduledDate: createdBooking.scheduledDate,
    timeSlot: createdBooking.timeSlot,
    address: `${createdBooking.address.addressLine1}, ${createdBooking.address.city} - ${createdBooking.address.postalCode}`,
    // Technician phone is never returned to customers (staff-login abuse chain).
    technician: createdBooking.assignedTech
      ? {
          name: createdBooking.assignedTech.fullName,
          rating: createdBooking.assignedTech.rating,
          vehicle: createdBooking.assignedTech.vehicleType,
        }
      : null,
  };
}

const bookingInclude = {
  deviceModel: { include: { brand: true } },
  address: true,
  assignedTech: true,
  repairItems: { include: { repairService: true } },
} as const;

const bookingCreateLimiter = rateLimit({ prefix: "booking_create_ip", max: 20, windowMs: 10 * 60 * 1000 });

// POST /api/bookings - Create new authenticated booking atomically.
// Idempotency: send Idempotency-Key header and/or clientRequestId body field;
// a duplicate for the same user returns the original booking with 200.
bookingRouter.post("/", authenticate, bookingCreateLimiter, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = createBookingSchema.parse(req.body);
    const userId = req.user!.userId;

    const headerKeyRaw = req.headers["idempotency-key"];
    const headerKey = Array.isArray(headerKeyRaw) ? headerKeyRaw[0] : headerKeyRaw;
    const clientRequestId = (data.clientRequestId || headerKey || "").trim() || null;
    if (clientRequestId && !CLIENT_REQUEST_ID_PATTERN.test(clientRequestId)) {
      return res.status(400).json({ success: false, message: "Invalid Idempotency-Key" });
    }

    // Idempotent replay: return the original instead of creating a duplicate.
    if (clientRequestId) {
      const existing = await prisma.booking.findFirst({
        where: { userId, clientRequestId },
        include: bookingInclude,
      });
      if (existing) {
        return res.status(200).json({
          success: true,
          message: "Booking already created",
          booking: formatCreatedBooking(existing),
        });
      }
    }

    const dateCheck = validateScheduledDate(data.scheduledDate);
    if ("error" in dateCheck) {
      return res.status(400).json({ success: false, message: dateCheck.error });
    }
    const parsedDate = dateCheck.date;

    if (!isServiceAreaCity(data.address.city)) {
      return res.status(400).json({
        success: false,
        message: "Doorstep service is not available in this city yet",
      });
    }

    // deviceImages: storage-issued URLs only, or ownership-checked upload ids.
    const imageUrls: string[] = [];
    for (const u of data.deviceImages ?? []) {
      if (!isAllowedStorageUrl(u)) {
        return res.status(400).json({
          success: false,
          message: "Device images must be uploaded through the app first",
        });
      }
      imageUrls.push(u);
    }
    const uploadIds = Array.from(new Set(data.deviceImageUploadIds ?? []));
    if (uploadIds.length > 0) {
      const uploads = await prisma.upload.findMany({
        where: { id: { in: uploadIds }, userId },
        select: { id: true, url: true },
      });
      if (uploads.length !== uploadIds.length) {
        return res.status(400).json({
          success: false,
          message: "One or more uploaded images were not found",
        });
      }
      for (const id of uploadIds) {
        const found = uploads.find((u) => u.id === id);
        if (found) imageUrls.push(found.url);
      }
    }
    if (imageUrls.length > MAX_DEVICE_IMAGES) {
      return res.status(400).json({
        success: false,
        message: `At most ${MAX_DEVICE_IMAGES} device images are allowed`,
      });
    }

    const uniqueRepairIds = Array.from(new Set(data.repairServiceIds));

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
    const tierNote = pricedRepairs.map(({ repair, warrantyDays }) =>
      `${repair.title}: ${warrantyDays} days`
    ).join(", ");
    const combinedNotes = [data.problemNotes?.trim(), `${data.partTier} request. Warranty: ${tierNote}`]
      .filter(Boolean).join(" | ");

    let createdBooking: any = null;
    for (let attempt = 0; attempt < 3; attempt++) {
      const bookingNumber = generateBookingNumber();
      try {
        createdBooking = await prisma.$transaction(async (tx) => {
          // Serialize submissions for one customer before reading the active count.
          await tx.$queryRaw`SELECT id FROM "User" WHERE id = ${userId} FOR UPDATE`;
          if (clientRequestId) {
            const existing = await tx.booking.findFirst({
              where: { userId, clientRequestId }, include: bookingInclude,
            });
            if (existing) return { replay: existing };
          }
          const count = await tx.booking.count({
            where: { userId, status: { notIn: ACTIVE_STATUSES_EXCLUDED } },
          });
          if (count >= MAX_ACTIVE_BOOKINGS_PER_USER) return null;

          const [technician] = await tx.$queryRaw<{ id: string; fullName: string }[]>`
            SELECT t.id, t."fullName" FROM "Technician" t
            LEFT JOIN "Booking" b ON b."assignedTechId" = t.id
              AND b.status NOT IN ('CANCELLED', 'PAYMENT_COMPLETED')
            WHERE t."isActive"
            GROUP BY t.id
            ORDER BY count(b.id), t.rating DESC, t.id
            LIMIT 1`;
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
            { stageIndex: 2, stageCode: "TECH_ASSIGNED", title: "Technician Assigned", description: `${technician?.fullName || "Fixilex Certified Technician"} has been assigned to your service ticket.`, isCompleted: false, isCurrent: hasTech },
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
              clientRequestId,
              deviceModelId: device.id,
              addressId: address.id,
              scheduledDate: parsedDate,
              timeSlot: data.timeSlot,
              problemNotes: combinedNotes || null,
              deviceImagesJson: imageUrls.length > 0 ? JSON.stringify(imageUrls) : null,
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
            include: bookingInclude,
          });
        });
        if (!createdBooking) {
          return res.status(409).json({ success: false,
            message: `You already have ${MAX_ACTIVE_BOOKINGS_PER_USER} active bookings. Complete or cancel one first.` });
        }
        if (createdBooking.replay) {
          return res.status(200).json({ success: true, message: "Booking already created",
            booking: formatCreatedBooking(createdBooking.replay) });
        }
        break;
      } catch (err: any) {
        if (err?.code === "P2002") {
          // Concurrent duplicate submit with the same idempotency key:
          // return the winner's booking instead of an error.
          if (clientRequestId) {
            const existing = await prisma.booking.findFirst({
              where: { userId, clientRequestId },
              include: bookingInclude,
            });
            if (existing) {
              return res.status(200).json({
                success: true,
                message: "Booking already created",
                booking: formatCreatedBooking(existing),
              });
            }
          }
          if (attempt < 2) continue; // booking-number collision: retry
        }
        throw err;
      }
    }

    await writeAuditLog({
      actorId: userId,
      actorRole: req.user!.role,
      action: "booking.create",
      entity: "Booking",
      entityId: createdBooking.id,
      metadata: { assigned: Boolean(createdBooking.assignedTechId), totalAmount },
    });

    await notifyOrder(createdBooking.id,"staff");
    return res.status(201).json({
      success: true,
      message: "Booking created successfully",
      booking: formatCreatedBooking(createdBooking),
    });
  } catch (error) {
    return handleRouteError(res, error, "create booking");
  }
});

// GET /api/bookings - List bookings of authenticated user (paginated, capped)
bookingRouter.get("/", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const userId = req.user!.userId;
    const limit = Math.min(50, Math.max(1, Number(req.query.limit) || 50));
    const offset = Math.min(1000, Math.max(0, Number(req.query.offset) || 0));
    const bookings = await prisma.booking.findMany({
      where: { userId },
      orderBy: { createdAt: "desc" },
      take: limit,
      skip: offset,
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
  } catch (error) {
    return handleRouteError(res, error, "list bookings");
  }
});

const rescheduleSchema = z.object({
  scheduledDate: z.string().min(1, "New pickup date is required").max(40),
  timeSlot: z
    .string()
    .trim()
    .regex(TIME_SLOT_PATTERN, "Time slot must look like '10:00 AM - 12:00 PM'"),
});

// PATCH /api/bookings/:id/reschedule
bookingRouter.patch("/:id/reschedule", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = rescheduleSchema.parse(req.body);
    const dateCheck = validateScheduledDate(data.scheduledDate);
    if ("error" in dateCheck) {
      return res.status(400).json({ success: false, message: dateCheck.error });
    }
    const parsedDate = dateCheck.date;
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

    // Conditional update: only if the status is still what we just read,
    // so a concurrent advance/cancel wins instead of being overwritten.
    const result = await prisma.booking.updateMany({
      where: { id: booking.id, userId: req.user!.userId, status: booking.status },
      data: {
        scheduledDate: parsedDate,
        timeSlot: data.timeSlot,
      },
    });
    if (result.count === 0) {
      return res.status(409).json({
        success: false,
        message: "Booking changed just now. Please refresh and try again.",
      });
    }

    const updated = await prisma.booking.findUnique({ where: { id: booking.id } });
    return res.json({
      success: true,
      message: "Pickup slot updated cleanly.",
      booking: {
        id: booking.id,
        bookingNumber: booking.bookingNumber,
        scheduledDate: updated?.scheduledDate ?? parsedDate,
        timeSlot: updated?.timeSlot ?? data.timeSlot,
      },
    });
  } catch (error) {
    return handleRouteError(res, error, "reschedule booking");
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

    const cancelled = await prisma.$transaction(async (tx) => {
      const result = await tx.booking.updateMany({
        where: { id: booking.id, userId: req.user!.userId, status: booking.status },
        data: {
          status: "CANCELLED",
          lastActorId: req.user!.userId,
          lastActorRole: req.user!.role,
        },
      });
      if (result.count === 0) return false;
      await tx.orderTimelineEvent.updateMany({
        where: { bookingId: booking.id, isCurrent: true },
        data: { isCurrent: false },
      });
      return true;
    });
    if (!cancelled) {
      return res.status(409).json({
        success: false,
        message: "Booking changed just now. Please refresh and try again.",
      });
    }

    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "booking.cancel",
      entity: "Booking",
      entityId: booking.id,
      metadata: { fromStatus: booking.status },
    });

    await notifyOrder(booking.id,"staff");
    return res.json({
      success: true,
      message: "Booking cancelled cleanly.",
      bookingNumber: booking.bookingNumber,
    });
  } catch (error) {
    return handleRouteError(res, error, "cancel booking");
  }
});
