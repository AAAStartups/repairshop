import { Router, Request, Response } from "express";
import jwt from "jsonwebtoken";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, getJwtSecret } from "../middleware/auth.js";

export const authRouter = Router();

// Rate limiter map: phoneNumber -> Array of request timestamps
const otpRequestTimestamps = new Map<string, number[]>();
const MAX_REQUESTS = 5;
const WINDOW_MS = 10 * 60 * 1000; // 10 minutes

const sendOtpSchema = z.object({
  phoneNumber: z.string().min(10, "Phone number must be at least 10 digits"),
});

const verifyOtpSchema = z.object({
  phoneNumber: z.string().min(10),
  otp: z.string().length(6, "OTP must be 6 digits"),
  fullName: z.string().optional(),
});

// POST /api/auth/send-otp
authRouter.post("/send-otp", async (req: Request, res: Response) => {
  try {
    const { phoneNumber } = sendOtpSchema.parse(req.body);

    // Rate-limiting check
    const now = Date.now();
    const timestamps = (otpRequestTimestamps.get(phoneNumber) || []).filter(
      (ts) => now - ts < WINDOW_MS
    );

    if (timestamps.length >= MAX_REQUESTS) {
      const oldest = timestamps[0];
      const waitSeconds = Math.ceil((WINDOW_MS - (now - oldest)) / 1000);
      return res.status(429).json({
        success: false,
        message: `Too many OTP requests. Please try again in ${waitSeconds} seconds.`,
        retryAfterSeconds: waitSeconds,
      });
    }

    timestamps.push(now);
    otpRequestTimestamps.set(phoneNumber, timestamps);

    // In commercial dev mode, OTP is 123456 (or logged to console for test phones)
    console.log(`📲 [SMS GATEWAY SIMULATOR] Sent OTP '123456' to ${phoneNumber}`);

    return res.json({
      success: true,
      message: "OTP sent successfully to " + phoneNumber,
      expiresInSeconds: 300,
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// POST /api/auth/verify-otp
authRouter.post("/verify-otp", async (req: Request, res: Response) => {
  try {
    const { phoneNumber, otp, fullName } = verifyOtpSchema.parse(req.body);

    // Verify OTP logic (acceptance for 123456 or dynamic simulation)
    if (otp !== "123456") {
      return res.status(400).json({ success: false, message: "Invalid OTP. Use 123456 in dev mode." });
    }

    // Find or create user
    let user = await prisma.user.findUnique({
      where: { phoneNumber },
      include: { addresses: true },
    });

    if (!user) {
      user = await prisma.user.create({
        data: {
          phoneNumber,
          fullName: fullName || "QuickFix Member",
          isVerified: true,
        },
        include: { addresses: true },
      });
    } else if (fullName && (!user.fullName || user.fullName === "QuickFix Member")) {
      user = await prisma.user.update({
        where: { id: user.id },
        data: { fullName },
        include: { addresses: true },
      });
    }

    const token = jwt.sign(
      { userId: user.id, phoneNumber: user.phoneNumber, role: user.role },
      getJwtSecret(),
      { algorithm: "HS256", expiresIn: "30d" }
    );

    return res.json({
      success: true,
      token,
      user: {
        id: user.id,
        phoneNumber: user.phoneNumber,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
        addresses: user.addresses,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// GET /api/auth/me
authRouter.get("/me", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.user!.userId },
      include: {
        addresses: true,
        bookings: {
          orderBy: { createdAt: "desc" },
          take: 5,
          include: {
            deviceModel: { include: { brand: true } },
            repairItems: { include: { repairService: true } },
          },
        },
      },
    });

    if (!user) {
      return res.status(404).json({ success: false, message: "User not found" });
    }

    return res.json({ success: true, user });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

const updateProfileSchema = z.object({
  fullName: z.string().trim().min(2, "Name must be at least 2 characters").max(80).optional(),
  email: z.union([z.string().trim().email("Enter a valid email"), z.literal("")]).optional(),
});

// PATCH /api/auth/profile - Update signed-in member name / email
authRouter.patch("/profile", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateProfileSchema.parse(req.body);
    const updated = await prisma.user.update({
      where: { id: req.user!.userId },
      data: {
        ...(data.fullName !== undefined ? { fullName: data.fullName } : {}),
        ...(data.email !== undefined ? { email: data.email === "" ? null : data.email } : {}),
      },
      include: { addresses: true },
    });

    return res.json({
      success: true,
      user: {
        id: updated.id,
        phoneNumber: updated.phoneNumber,
        fullName: updated.fullName,
        email: updated.email,
        role: updated.role,
        addresses: updated.addresses,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

const saveAddressSchema = z.object({
  label: z.string().trim().min(1).max(30).default("Home"),
  addressLine1: z.string().trim().min(3, "Address is required"),
  addressLine2: z.string().trim().optional(),
  city: z.string().trim().min(2).default("Bengaluru"),
  state: z.string().trim().default("India"),
  postalCode: z.string().trim().min(4).max(10),
});

// GET /api/auth/addresses - Deduplicated saved addresses for 1-tap pickup selection
authRouter.get("/addresses", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const raw = await prisma.address.findMany({
      where: { userId: req.user!.userId },
      orderBy: [{ isDefault: "desc" }, { updatedAt: "desc" }],
      take: 20,
    });

    const seen = new Set<string>();
    const addresses = [];
    for (const a of raw) {
      const key = `${a.addressLine1.trim().toLowerCase()}|${a.postalCode.trim()}`;
      if (seen.has(key)) continue;
      seen.add(key);
      addresses.push(a);
      if (addresses.length >= 6) break;
    }

    return res.json({ success: true, addresses });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
  }
});

// POST /api/auth/addresses - Save a pickup address to member profile
authRouter.post("/addresses", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = saveAddressSchema.parse(req.body);
    const created = await prisma.address.create({
      data: {
        userId: req.user!.userId,
        label: data.label,
        addressLine1: data.addressLine1,
        addressLine2: data.addressLine2,
        city: data.city,
        state: data.state,
        postalCode: data.postalCode,
      },
    });
    return res.status(201).json({ success: true, address: created });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// ---------------------------------------------------------------------------
// Staff (Technician & Admin) Restricted OTP Login — pre-registered accounts only
// ---------------------------------------------------------------------------
const staffSendOtpSchema = z.object({
  phoneNumber: z.string().trim().min(10, "Phone number must be at least 10 digits").max(20),
  portal: z.enum(["TECHNICIAN", "ADMIN"]),
});

const staffVerifyOtpSchema = z.object({
  phoneNumber: z.string().trim().min(10).max(20),
  otp: z.string().length(6, "OTP must be 6 digits"),
  portal: z.enum(["TECHNICIAN", "ADMIN"]),
});

function phoneCandidates(raw: string): string[] {
  const trimmed = raw.trim();
  const digits = trimmed.replace(/\D/g, "");
  const out = new Set<string>([trimmed]);
  if (digits.length === 10) {
    out.add(digits);
    out.add(`+91${digits}`);
  } else if (digits.length === 12 && digits.startsWith("91")) {
    out.add(`+${digits}`);
    out.add(digits.slice(2));
  }
  return Array.from(out);
}

function isAuthorizedForPortal(role: string, portal: "TECHNICIAN" | "ADMIN"): boolean {
  if (portal === "ADMIN") return role === "ADMIN";
  return role === "TECHNICIAN" || role === "ADMIN";
}

// POST /api/auth/staff/send-otp
authRouter.post("/staff/send-otp", async (req: Request, res: Response) => {
  try {
    const { phoneNumber, portal } = staffSendOtpSchema.parse(req.body);
    const candidates = phoneCandidates(phoneNumber);

    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: candidates } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. This number is not registered for the ${portal} portal.`,
      });
    }

    const now = Date.now();
    const key = `staff:${user.phoneNumber}`;
    const timestamps = (otpRequestTimestamps.get(key) || []).filter(
      (ts) => now - ts < WINDOW_MS
    );
    if (timestamps.length >= MAX_REQUESTS) {
      const oldest = timestamps[0];
      const waitSeconds = Math.ceil((WINDOW_MS - (now - oldest)) / 1000);
      return res.status(429).json({
        success: false,
        message: `Too many OTP requests. Please try again in ${waitSeconds} seconds.`,
        retryAfterSeconds: waitSeconds,
      });
    }
    timestamps.push(now);
    otpRequestTimestamps.set(key, timestamps);

    console.log(`📲 [STAFF OTP] Portal=${portal} Phone=${user.phoneNumber}`);
    return res.json({
      success: true,
      message: `Staff OTP sent to ${user.phoneNumber}`,
      expiresInSeconds: 300,
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// POST /api/auth/staff/verify-otp
authRouter.post("/staff/verify-otp", async (req: Request, res: Response) => {
  try {
    const { phoneNumber, otp, portal } = staffVerifyOtpSchema.parse(req.body);
    if (otp !== "123456") {
      return res.status(400).json({ success: false, message: "Invalid OTP. Use 123456 in dev mode." });
    }

    const candidates = phoneCandidates(phoneNumber);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: candidates } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. Account lacks ${portal} authorization.`,
      });
    }

    const token = jwt.sign(
      { userId: user.id, phoneNumber: user.phoneNumber, role: user.role },
      getJwtSecret(),
      { algorithm: "HS256", expiresIn: "30d" }
    );

    return res.json({
      success: true,
      token,
      user: {
        id: user.id,
        phoneNumber: user.phoneNumber,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// POST /api/auth/staff/direct-login (Temporary no-OTP testing login for pre-registered staff)
authRouter.post("/staff/direct-login", async (req: Request, res: Response) => {
  try {
    const { phoneNumber, portal } = staffSendOtpSchema.parse(req.body);
    const candidates = phoneCandidates(phoneNumber);

    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: candidates } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. This number is not registered for the ${portal} portal.`,
      });
    }

    const token = jwt.sign(
      { userId: user.id, phoneNumber: user.phoneNumber, role: user.role },
      getJwtSecret(),
      { algorithm: "HS256", expiresIn: "30d" }
    );

    return res.json({
      success: true,
      token,
      user: {
        id: user.id,
        phoneNumber: user.phoneNumber,
        fullName: user.fullName,
        email: user.email,
        role: user.role,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});
