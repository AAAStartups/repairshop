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

function extractPhoneDigits(raw: string): string {
  return raw.trim().replace(/\D/g, "");
}

function isValidPhoneInput(raw: string): boolean {
  const digits = extractPhoneDigits(raw);
  return digits.length >= 10 && digits.length <= 15;
}

function normalizePhone(raw: string): string {
  const digits = extractPhoneDigits(raw);
  if (digits.length === 10) return `+91${digits}`;
  if (digits.length === 11 && digits.startsWith("0")) {
    return `+91${digits.slice(1)}`;
  }
  if (digits.length === 12 && digits.startsWith("91")) return `+${digits}`;
  return `+${digits}`;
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

type OtpChannel = "whatsapp" | "sms" | "dev";

function getWhatsAppConfig(): {
  accessToken: string;
  phoneNumberId: string;
  graphVersion: string;
  templateName: string;
  templateLang: string;
  templateHasButton: boolean;
} | null {
  if (process.env.DISABLE_WHATSAPP_OTP === "true") return null;
  const accessToken = (process.env.WHATSAPP_ACCESS_TOKEN || "").trim();
  const phoneNumberId = (process.env.WHATSAPP_PHONE_NUMBER_ID || "").trim();
  if (!accessToken || !phoneNumberId) return null;
  return {
    accessToken,
    phoneNumberId,
    graphVersion: (process.env.WHATSAPP_GRAPH_VERSION || "v22.0").trim(),
    templateName: (process.env.WHATSAPP_AUTH_TEMPLATE_NAME || "").trim(),
    templateLang: (process.env.WHATSAPP_AUTH_TEMPLATE_LANG || "en_US").trim(),
    templateHasButton: process.env.WHATSAPP_TEMPLATE_HAS_BUTTON !== "false",
  };
}

function hasExternalOtpProvider(): boolean {
  return Boolean(
    getWhatsAppConfig() ||
      (process.env.MSG91_AUTH_KEY && process.env.MSG91_TEMPLATE_ID) ||
      process.env.TWILIO_ACCOUNT_SID
  );
}

async function sendWhatsAppOtp(
  cfg: NonNullable<ReturnType<typeof getWhatsAppConfig>>,
  phoneNumber: string,
  code: string
): Promise<void> {
  const recipient = phoneNumber.replace(/\D/g, "");
  const endpoint = `https://graph.facebook.com/${cfg.graphVersion}/${cfg.phoneNumberId}/messages`;

  const payload = cfg.templateName
    ? {
        messaging_product: "whatsapp",
        to: recipient,
        type: "template",
        template: {
          name: cfg.templateName,
          language: { code: cfg.templateLang },
          components: [
            {
              type: "body",
              parameters: [{ type: "text", text: code }],
            },
            ...(cfg.templateHasButton
              ? [
                  {
                    type: "button",
                    sub_type: "url",
                    index: "0",
                    parameters: [{ type: "text", text: code }],
                  },
                ]
              : []),
          ],
        },
      }
    : {
        messaging_product: "whatsapp",
        recipient_type: "individual",
        to: recipient,
        type: "text",
        text: {
          preview_url: false,
          body: `Your KaptonLab verification OTP is *${code}*. Valid for 5 minutes. Do not share this code with anyone.`,
        },
      };

  const resp = await fetch(endpoint, {
    method: "POST",
    headers: {
      Authorization: `Bearer ${cfg.accessToken}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });

  if (!resp.ok) {
    let metaMessage = `HTTP ${resp.status}`;
    let metaCode: number | undefined;
    try {
      const errJson = (await resp.json()) as {
        error?: { message?: string; code?: number; error_data?: { details?: string } };
      };
      metaCode = errJson?.error?.code;
      metaMessage =
        errJson?.error?.error_data?.details ||
        errJson?.error?.message ||
        metaMessage;
    } catch {}

    if (metaCode === 131030) {
      throw new Error(
        `WhatsApp Sandbox (#131030): Add ${phoneNumber} to allowed test recipients in Meta API Setup.`
      );
    }
    if (metaCode === 131047) {
      throw new Error(
        `WhatsApp Sandbox (#131047): Reply "Hi" to your Meta test WhatsApp number from ${phoneNumber} first, or set WHATSAPP_AUTH_TEMPLATE_NAME.`
      );
    }
    if (resp.status === 401 || metaCode === 190) {
      throw new Error(
        "WhatsApp token expired or invalid. Generate a fresh WHATSAPP_ACCESS_TOKEN in Meta API Setup and update Worker secret."
      );
    }
    throw new Error(`WhatsApp OTP failed: ${metaMessage}`);
  }
}

async function dispatchOtp(phoneNumber: string, code: string): Promise<OtpChannel> {
  const waCfg = getWhatsAppConfig();
  if (waCfg) {
    await sendWhatsAppOtp(waCfg, phoneNumber, code);
    return "whatsapp";
  }

  if (process.env.MSG91_AUTH_KEY && process.env.MSG91_TEMPLATE_ID) {
    const resp = await fetch("https://control.msg91.com/api/v5/otp", {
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
    if (!resp.ok) {
      throw new Error(`SMS provider failed (${resp.status})`);
    }
    return "sms";
  }

  console.log(`📲 [DEV OTP] Issued dev OTP challenge for ${phoneNumber}`);
  return "dev";
}

function allowDevOtp(): boolean {
  return (
    (!hasExternalOtpProvider() || process.env.ALLOW_DEV_OTP_FALLBACK === "true") &&
    process.env.DISABLE_DEV_OTP !== "true"
  );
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

  const useDevCode = !hasExternalOtpProvider() && process.env.DISABLE_DEV_OTP !== "true";
  const code = useDevCode ? "123456" : String(crypto.randomInt(100000, 999999));
  const challenge = await prisma.otpChallenge.create({
    data: {
      phoneNumber,
      portal,
      codeHash: hashOtp(code, phoneNumber, portal),
      expiresAt: new Date(Date.now() + OTP_TTL_MS),
    },
  });

  try {
    const channel = await dispatchOtp(phoneNumber, code);
    return { rateLimited: false as const, channel };
  } catch (err) {
    await prisma.otpChallenge.delete({ where: { id: challenge.id } }).catch(() => {});
    throw err;
  }
}

async function verifyOtpChallenge(
  phoneNumber: string,
  otp: string,
  portal: "CUSTOMER" | "TECHNICIAN" | "ADMIN"
): Promise<{ ok: true } | { ok: false; message: string }> {
  const challenge = await prisma.otpChallenge.findFirst({
    where: {
      phoneNumber: { in: phoneCandidates(phoneNumber) },
      portal,
      consumedAt: null,
      expiresAt: { gt: new Date() },
    },
    orderBy: { createdAt: "desc" },
  });

  if (!challenge) {
    return { ok: false, message: "OTP expired or not requested. Please request a new OTP." };
  }

  if (challenge.attempts >= MAX_VERIFY_ATTEMPTS) {
    return { ok: false, message: "Too many failed OTP attempts. Please request a new OTP." };
  }

  const expectedBuf = Buffer.from(hashOtp(otp, challenge.phoneNumber, portal), "hex");
  const actualBuf = Buffer.from(challenge.codeHash, "hex");
  const matchesHash =
    expectedBuf.length === actualBuf.length &&
    crypto.timingSafeEqual(expectedBuf, actualBuf);
  const matchesDev = allowDevOtp() && otp === "123456";

  if (!matchesHash && !matchesDev) {
    await prisma.otpChallenge.update({
      where: { id: challenge.id },
      data: { attempts: { increment: 1 } },
    });
    return { ok: false, message: "Invalid OTP. Please check and try again." };
  }

  const consumed = await prisma.otpChallenge.updateMany({
    where: { id: challenge.id, consumedAt: null },
    data: { consumedAt: new Date() },
  });
  if (consumed.count !== 1) {
    return { ok: false, message: "OTP already used. Please request a new OTP." };
  }
  return { ok: true };
}

const sendOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10, "Phone number must be at least 10 digits")
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid phone number"),
});

const verifyOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10)
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid phone number"),
  otp: z.string().trim().regex(/^\d{6}$/, "OTP must be 6 digits"),
  fullName: z.preprocess(
    (value) => {
      if (typeof value !== "string") return value;
      const trimmed = value.trim();
      return trimmed.length === 0 ? undefined : trimmed;
    },
    z.string().min(2).max(80).nullish()
  ),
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
      channel: result.channel,
      message:
        result.channel === "whatsapp"
          ? `OTP sent via WhatsApp to ${normalized}`
          : `OTP sent successfully to ${normalized}`,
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
      try {
        user = await prisma.user.create({
          data: {
            phoneNumber: normalized,
            fullName: fullName || "KaptonLab Member",
            role: "CUSTOMER",
            isVerified: true,
          },
          include: { addresses: true },
        });
      } catch (createErr: any) {
        if (createErr?.code === "P2002") {
          user = await prisma.user.findFirst({
            where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
            include: { addresses: true },
          });
        } else {
          throw createErr;
        }
      }
      if (!user) {
        return res.status(500).json({ success: false, message: "Could not provision customer profile" });
      }
    } else if (
      fullName &&
      (!user.fullName ||
        user.fullName === "QuickFix Member" ||
        user.fullName === "KaptonLab Member")
    ) {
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
        portal: "CUSTOMER",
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
      select: {
        id: true,
        phoneNumber: true,
        fullName: true,
        email: true,
        role: true,
        isVerified: true,
        createdAt: true,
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

const updateProfileSchema = z
  .object({
    fullName: z.string().trim().min(2, "Name must be at least 2 characters").max(80).optional(),
    email: z.string().trim().email("Enter a valid email address").or(z.literal("")).nullish(),
  })
  .refine((d) => d.fullName !== undefined || d.email !== undefined, {
    message: "Provide fullName or email to update",
  });

// PATCH /api/auth/profile
authRouter.patch("/profile", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const data = updateProfileSchema.parse(req.body);
    const updateData: { fullName?: string; email?: string | null } = {};
    if (data.fullName !== undefined) {
      updateData.fullName = data.fullName;
    }
    if (data.email !== undefined) {
      updateData.email = data.email && data.email.length > 0 ? data.email : null;
    }
    const updated = await prisma.user.update({
      where: { id: req.user!.userId },
      data: updateData,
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
    if (error?.code === "P2002") {
      return res.status(409).json({ success: false, message: "Email address is already linked to another account" });
    }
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
  phoneNumber: z
    .string()
    .trim()
    .min(10, "Phone number must be at least 10 digits")
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid phone number"),
  portal: z.enum(["TECHNICIAN", "ADMIN"]),
});

const staffVerifyOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10)
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid phone number"),
  otp: z.string().trim().regex(/^\d{6}$/, "OTP must be 6 digits"),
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
      channel: result.channel,
      message:
        result.channel === "whatsapp"
          ? `Staff OTP sent via WhatsApp to ${user.phoneNumber}`
          : `Staff OTP sent to ${user.phoneNumber}`,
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
        portal,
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
        portal,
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
