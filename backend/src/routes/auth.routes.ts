import crypto from "node:crypto";
import { Router, Request, Response } from "express";
import jwt from "jsonwebtoken";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest, getJwtSecret } from "../middleware/auth.js";
import { rateLimit } from "../middleware/rateLimit.js";

export const authRouter = Router();

const MAX_OTP_REQUESTS = 5;
const OTP_WINDOW_MS = 10 * 60 * 1000; // 10 minutes
const OTP_TTL_MS = 5 * 60 * 1000; // 5 minutes
const MAX_VERIFY_ATTEMPTS = 5;

function normalizePhone(raw: string): string {
  const trimmed = raw.trim();
  const digits = trimmed.replace(/\D/g, "");
  if (digits.length === 10) return `+91${digits}`;
  if (digits.length === 12 && digits.startsWith("91")) return `+${digits}`;
  return trimmed.startsWith("+") ? trimmed : `+${digits}`;
}

function phoneCandidates(raw: string): string[] {
  const trimmed = raw.trim();
  const normalized = normalizePhone(trimmed);
  const digits = trimmed.replace(/\D/g, "");
  const out = new Set<string>([trimmed, normalized]);
  if (digits.length === 10) out.add(digits);
  if (digits.length === 12 && digits.startsWith("91")) out.add(digits.slice(2));
  return Array.from(out);
}

function hashOtp(code: string, phoneNumber: string, portal: string): string {
  return crypto.createHash("sha256").update(`${portal}:${phoneNumber}:${code}`).digest("hex");
}

function hasExternalSmsProvider(): boolean {
  return Boolean(process.env.MSG91_AUTH_KEY || process.env.TWILIO_ACCOUNT_SID);
}

async function dispatchSms(phoneNumber: string, code: string): Promise<void> {
  if (process.env.MSG91_AUTH_KEY && process.env.MSG91_TEMPLATE_ID) {
    await fetch("https://control.msg91.com/api/v5/otp", {
      method: "POST",
      headers: {
        authkey: process.env.MSG91_AUTH_KEY,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        template_id: process.env.MSG91_TEMPLATE_ID,
        mobile: phoneNumber.replace(/\D/g, ""),
        otp: code,
      }),
    });
    return;
  }
  console.log(`📲 [SMS GATEWAY] Issued OTP challenge for ${phoneNumber}`);
}

async function issueOtpChallenge(phoneNumber: string, portal: "CUSTOMER" | "TECHNICIAN" | "ADMIN") {
  const since = new Date(Date.now() - OTP_WINDOW_MS);
  const recentCount = await prisma.otpChallenge.count({
    where: {
      phoneNumber,
      portal,
      createdAt: { gte: since },
    },
  });

  if (recentCount >= MAX_OTP_REQUESTS) {
    return { rateLimited: true as const, retryAfterSeconds: 600 };
  }

  const code = String(crypto.randomInt(100000, 999999));
  await prisma.otpChallenge.create({
    data: {
      phoneNumber,
      portal,
      codeHash: hashOtp(code, phoneNumber, portal),
      expiresAt: new Date(Date.now() + OTP_TTL_MS),
    },
  });

  await dispatchSms(phoneNumber, code);
  return { rateLimited: false as const };
}

async function verifyOtpChallenge(
  phoneNumber: string,
  otp: string,
  portal: "CUSTOMER" | "TECHNICIAN" | "ADMIN"
): Promise<{ ok: true } | { ok: false; message: string }> {
  const allowDevOtp = !hasExternalSmsProvider() && process.env.DISABLE_DEV_OTP !== "true";
  const challenge = await prisma.otpChallenge.findFirst({
    where: {
      phoneNumber: { in: phoneCandidates(phoneNumber) },
      portal,
      consumedAt: null,
      expiresAt: { gt: new Date() },
    },
    orderBy: { createdAt: "desc" },
  });

  if (challenge) {
    if (challenge.attempts >= MAX_VERIFY_ATTEMPTS) {
      return { ok: false, message: "Too many failed OTP attempts. Please request a new OTP." };
    }

    const expectedHash = hashOtp(otp, challenge.phoneNumber, portal);
    const matchesHash = crypto.timingSafeEqual(
      Buffer.from(expectedHash, "hex"),
      Buffer.from(challenge.codeHash, "hex")
    );
    const matchesDev = allowDevOtp && otp === "123456";

    if (!matchesHash && !matchesDev) {
      await prisma.otpChallenge.update({
        where: { id: challenge.id },
        data: { attempts: { increment: 1 } },
      });
      return { ok: false, message: "Invalid OTP. Please check and try again." };
    }

    await prisma.otpChallenge.update({
      where: { id: challenge.id },
      data: { consumedAt: new Date() },
    });
    return { ok: true };
  }

  // Fallback only when no external SMS provider is configured yet (dev/staging mode)
  if (allowDevOtp && otp === "123456") {
    return { ok: true };
  }

  return { ok: false, message: "OTP expired or not requested. Please request a new OTP." };
}

const sendOtpSchema = z.object({
  phoneNumber: z.string().trim().min(10, "Phone number must be at least 10 digits").max(20),
});

const verifyOtpSchema = z.object({
  phoneNumber: z.string().trim().min(10).max(20),
  otp: z.string().length(6, "OTP must be 6 digits"),
  fullName: z.string().trim().min(2).max(80).optional(),
});

// POST /api/auth/send-otp
const sendOtpIpLimiter = rateLimit({ prefix: "auth_send_otp_ip", max: 15, windowMs: 10 * 60 * 1000 });
const verifyOtpIpLimiter = rateLimit({ prefix: "auth_verify_otp_ip", max: 25, windowMs: 10 * 60 * 1000 });
const staffLoginIpLimiter = rateLimit({ prefix: "staff_login_ip", max: 15, windowMs: 10 * 60 * 1000 });

authRouter.post("/send-otp", sendOtpIpLimiter, async (req: Request, res: Response) => {
  try {
    const { phoneNumber } = sendOtpSchema.parse(req.body);
    const normalized = normalizePhone(phoneNumber);
    const result = await issueOtpChallenge(normalized, "CUSTOMER");
    if (result.rateLimited) {
      return res.status(429).json({
        success: false,
        message: "Too many OTP requests. Please try again in 10 minutes.",
        retryAfterSeconds: result.retryAfterSeconds,
      });
    }
    return res.json({
      success: true,
      message: `OTP sent successfully to ${normalized}`,
      expiresInSeconds: 300,
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

// POST /api/auth/verify-otp
authRouter.post("/verify-otp", verifyOtpIpLimiter, async (req: Request, res: Response) => {
  try {
    const { phoneNumber, otp, fullName } = verifyOtpSchema.parse(req.body);
    const normalized = normalizePhone(phoneNumber);

    const check = await verifyOtpChallenge(normalized, otp, "CUSTOMER");
    if (!check.ok) {
      return res.status(400).json({ success: false, message: check.message });
    }

    let user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
      include: { addresses: true },
    });

    if (!user) {
      user = await prisma.user.create({
        data: {
          phoneNumber: normalized,
          fullName: fullName || "QuickFix Member",
          role: "CUSTOMER",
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
      {
        userId: user.id,
        phoneNumber: user.phoneNumber,
        role: user.role,
        tokenVersion: user.tokenVersion,
      },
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

// POST /api/auth/logout - Revokes all active JWTs for this user via tokenVersion increment
authRouter.post("/logout", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    await prisma.user.update({
      where: { id: req.user!.userId },
      data: { tokenVersion: { increment: 1 } },
    });
    return res.json({ success: true, message: "Logged out and session tokens revoked" });
  } catch (error: any) {
    return res.status(500).json({ success: false, message: error.message });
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
  fullName: z.string().trim().min(2, "Name must be at least 2 characters").max(80),
  email: z.string().trim().email("Enter a valid email address").optional().or(z.literal("")),
});

// PATCH /api/auth/profile
authRouter.patch("/profile", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateProfileSchema.parse(req.body);
    const updated = await prisma.user.update({
      where: { id: req.user!.userId },
      data: {
        fullName: data.fullName,
        email: data.email && data.email.length > 0 ? data.email : null,
      },
    });

    return res.json({
      success: true,
      user: {
        id: updated.id,
        phoneNumber: updated.phoneNumber,
        fullName: updated.fullName,
        email: updated.email,
        role: updated.role,
      },
    });
  } catch (error: any) {
    return res.status(400).json({ success: false, message: error.errors?.[0]?.message || error.message });
  }
});

const saveAddressSchema = z.object({
  label: z.string().trim().min(1).max(30).default("Home"),
  addressLine1: z.string().trim().min(3, "Address line is required").max(200),
  addressLine2: z.string().trim().max(200).optional(),
  city: z.string().trim().min(2).max(60).default("Bengaluru"),
  state: z.string().trim().min(2).max(60).default("Karnataka"),
  postalCode: z.string().trim().min(4).max(10),
});

// GET /api/auth/addresses
authRouter.get("/addresses", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const rows = await prisma.address.findMany({
      where: { userId: req.user!.userId },
      orderBy: [{ isDefault: "desc" }, { createdAt: "desc" }],
      take: 20,
    });

    const seen = new Set<string>();
    const addresses = [];
    for (const a of rows) {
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

// POST /api/auth/addresses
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
// Staff (Technician & Admin) Restricted Login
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

function isAuthorizedForPortal(role: string, portal: "TECHNICIAN" | "ADMIN"): boolean {
  if (portal === "ADMIN") return role === "ADMIN";
  return role === "TECHNICIAN" || role === "ADMIN";
}

// POST /api/auth/staff/send-otp
authRouter.post("/staff/send-otp", sendOtpIpLimiter, async (req: Request, res: Response) => {
  try {
    const { phoneNumber, portal } = staffSendOtpSchema.parse(req.body);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. This number is not registered for the ${portal} portal.`,
      });
    }

    const result = await issueOtpChallenge(user.phoneNumber, portal);
    if (result.rateLimited) {
      return res.status(429).json({
        success: false,
        message: "Too many OTP requests. Please try again in 10 minutes.",
        retryAfterSeconds: result.retryAfterSeconds,
      });
    }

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
authRouter.post("/staff/verify-otp", verifyOtpIpLimiter, async (req: Request, res: Response) => {
  try {
    const { phoneNumber, otp, portal } = staffVerifyOtpSchema.parse(req.body);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. Account lacks ${portal} authorization.`,
      });
    }

    const check = await verifyOtpChallenge(user.phoneNumber, otp, portal);
    if (!check.ok) {
      return res.status(400).json({ success: false, message: check.message });
    }

    const token = jwt.sign(
      {
        userId: user.id,
        phoneNumber: user.phoneNumber,
        role: user.role,
        tokenVersion: user.tokenVersion,
      },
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

// POST /api/auth/staff/direct-login (Disabled cleanly when DISABLE_DIRECT_STAFF_LOGIN=true)
authRouter.post("/staff/direct-login", staffLoginIpLimiter, async (req: Request, res: Response) => {
  try {
    if (process.env.DISABLE_DIRECT_STAFF_LOGIN === "true") {
      return res.status(403).json({
        success: false,
        message: "Direct staff login is disabled in this environment. Please use OTP verification.",
      });
    }

    const { phoneNumber, portal } = staffSendOtpSchema.parse(req.body);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. This number is not registered for the ${portal} portal.`,
      });
    }

    const token = jwt.sign(
      {
        userId: user.id,
        phoneNumber: user.phoneNumber,
        role: user.role,
        tokenVersion: user.tokenVersion,
      },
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
