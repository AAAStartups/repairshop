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

/**
 * Canonical identity is the Indian mobile number: 10 digits starting 6-9,
 * optionally prefixed with +91 / 91 / 0 and with spaces or dashes. Stored
 * form is +91XXXXXXXXXX (the form customer creation has always used).
 * Restricting OTP issuance to Indian mobiles blocks OTP pumping to
 * international numbers; any legacy non-Indian account can no longer log
 * in by OTP and would need manual migration.
 */
function indianMobileDigits(raw: string): string | null {
  const digits = extractPhoneDigits(raw);
  let local: string | null = null;
  if (digits.length === 10) local = digits;
  else if (digits.length === 11 && digits.startsWith("0")) local = digits.slice(1);
  else if (digits.length === 12 && digits.startsWith("91")) local = digits.slice(2);
  if (!local || !/^[6-9]\d{9}$/.test(local)) return null;
  return local;
}

function isValidPhoneInput(raw: string): boolean {
  return indianMobileDigits(raw) !== null;
}

function normalizePhone(raw: string): string {
  const local = indianMobileDigits(raw);
  // Callers validate with isValidPhoneInput (via Zod) before normalising;
  // the fallback keeps this total for already-stored values.
  return local ? `+91${local}` : raw.trim();
}

/** All stored spellings of the same number, so legacy rows still resolve. */
function phoneCandidates(raw: string): string[] {
  const local = indianMobileDigits(raw);
  if (!local) return [raw.trim()];
  return [`+91${local}`, local, `91${local}`, `0${local}`];
}

/**
 * HMAC-SHA256 keyed with OTP_HASH_SECRET when set (>= 32 chars), otherwise
 * JWT_SECRET. Replaces the unsalted SHA-256; outstanding challenges issued
 * before deploy simply stop matching (5-minute TTL, users re-request).
 */
function hashOtp(code: string, phoneNumber: string, portal: string): string {
  const dedicated = process.env.OTP_HASH_SECRET?.trim();
  if (dedicated && dedicated.length < 32) {
    throw new Error("OTP_HASH_SECRET must be at least 32 characters when set");
  }
  const key = dedicated || getJwtSecret();
  return crypto
    .createHmac("sha256", key)
    .update(`${portal}:${normalizePhone(phoneNumber)}:${code}`)
    .digest("hex");
}

const GENERIC_OTP_MESSAGE = "Invalid or expired OTP. Please request a new OTP.";

class OtpProviderUnavailableError extends Error {}

function requestIdOf(res: Response): string | undefined {
  return res.getHeader("X-Request-Id")?.toString();
}

/**
 * Central auth error response: Zod validation messages are safe to show;
 * everything else is generic (with requestId) so provider/DB/config error
 * text, which can embed phone numbers, never reaches clients.
 */
function sendAuthError(res: Response, error: any): Response {
  if (error instanceof OtpProviderUnavailableError) {
    return res.status(503).json({
      success: false,
      requestId: requestIdOf(res),
      message: "OTP service temporarily unavailable. Please try again shortly.",
    });
  }
  if (error instanceof z.ZodError) {
    const zodMessage = error.issues[0]?.message;
    if (typeof zodMessage === "string") {
      return res.status(400).json({ success: false, message: zodMessage });
    }
  }
  return res.status(500).json({
    success: false,
    requestId: requestIdOf(res),
    message: "Internal server error",
  });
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
  // Only providers dispatchOtp actually sends through count. Twilio was
  // previously counted here but never dispatched, which masked a missing
  // provider; it is deliberately not counted until dispatch is implemented.
  return Boolean(
    getWhatsAppConfig() || (process.env.MSG91_AUTH_KEY && process.env.MSG91_TEMPLATE_ID)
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
          body: `Your Fixilex verification OTP is *${code}*. Valid for 5 minutes. Do not share this code with anyone.`,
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
        "WhatsApp Sandbox (#131030): recipient is not in the allowed test recipients in Meta API Setup."
      );
    }
    if (metaCode === 131047) {
      throw new Error(
        "WhatsApp Sandbox (#131047): recipient must message the test number first, or set WHATSAPP_AUTH_TEMPLATE_NAME."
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

  if (allowDevOtp()) {
    console.log("[DEV OTP] Issued dev OTP challenge (development/test only)");
    return "dev";
  }

  // Fail closed: no real provider and dev OTP not explicitly allowed.
  throw new OtpProviderUnavailableError("No OTP provider configured");
}

/**
 * Dev OTP exists only under ALL of: NODE_ENV explicitly development/test,
 * ALLOW_DEV_OTP=true explicit opt-in, and DISABLE_DEV_OTP not set. In
 * production or any unknown environment it is never accepted, and there is
 * no fallback flag that can re-enable it there.
 */
function allowDevOtp(): boolean {
  const env = process.env.NODE_ENV;
  return (
    (env === "development" || env === "test") &&
    process.env.ALLOW_DEV_OTP === "true" &&
    process.env.DISABLE_DEV_OTP !== "true"
  );
}

async function issueOtpChallenge(rawPhoneNumber: string, portal: "CUSTOMER" | "TECHNICIAN" | "ADMIN") {
  const phoneNumber = normalizePhone(rawPhoneNumber);

  // Fail closed before consuming any issuance budget: in production (or an
  // unknown environment) with no real provider, OTP issuance is a 503,
  // never a silently-known dev code.
  const useDevCode = allowDevOtp() && !hasExternalOtpProvider();
  if (!hasExternalOtpProvider() && !useDevCode) {
    throw new OtpProviderUnavailableError("No OTP provider configured");
  }

  const code = useDevCode ? "123456" : String(crypto.randomInt(100000, 999999));
  const since = new Date(Date.now() - OTP_WINDOW_MS);

  // Count-and-create inside a serializable transaction so parallel requests
  // cannot all pass the cap check before any of them creates a challenge.
  // A serialization abort under contention is treated as rate-limited
  // (fail closed). Residual: dispatch happens after commit, so a provider
  // failure deletes the challenge and refunds that slot.
  let challenge: { id: string } | null;
  try {
    challenge = await prisma.$transaction(
      async (tx) => {
        const recentCount = await tx.otpChallenge.count({
          where: { phoneNumber, portal, createdAt: { gte: since } },
        });
        if (recentCount >= MAX_OTP_REQUESTS) return null;
        return tx.otpChallenge.create({
          data: {
            phoneNumber,
            portal,
            codeHash: hashOtp(code, phoneNumber, portal),
            expiresAt: new Date(Date.now() + OTP_TTL_MS),
          },
          select: { id: true },
        });
      },
      { isolationLevel: "Serializable" }
    );
  } catch (err: any) {
    if (err?.code === "P2034") {
      return { rateLimited: true as const, retryAfterSeconds: 600 };
    }
    throw err;
  }

  if (!challenge) {
    return { rateLimited: true as const, retryAfterSeconds: 600 };
  }

  try {
    const channel = await dispatchOtp(phoneNumber, code);
    return { rateLimited: false as const, channel };
  } catch {
    await prisma.otpChallenge.delete({ where: { id: challenge.id } }).catch(() => {});
    // Provider error text can embed phone numbers; never propagate it.
    throw new OtpProviderUnavailableError("OTP dispatch failed");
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
    return { ok: false, message: GENERIC_OTP_MESSAGE };
  }

  // Atomically claim one attempt before comparing, conditional on the cap,
  // expiry and unconsumed state, so parallel guesses cannot exceed
  // MAX_VERIFY_ATTEMPTS. The claim counts whether the guess is right or not.
  const claimed = await prisma.otpChallenge.updateMany({
    where: {
      id: challenge.id,
      consumedAt: null,
      expiresAt: { gt: new Date() },
      attempts: { lt: MAX_VERIFY_ATTEMPTS },
    },
    data: { attempts: { increment: 1 } },
  });
  if (claimed.count !== 1) {
    return { ok: false, message: GENERIC_OTP_MESSAGE };
  }

  const expectedBuf = Buffer.from(hashOtp(otp, challenge.phoneNumber, portal), "hex");
  const actualBuf = Buffer.from(challenge.codeHash, "hex");
  const matchesHash =
    expectedBuf.length === actualBuf.length &&
    crypto.timingSafeEqual(expectedBuf, actualBuf);
  const matchesDev = allowDevOtp() && !hasExternalOtpProvider() && otp === "123456";

  if (!matchesHash && !matchesDev) {
    return { ok: false, message: GENERIC_OTP_MESSAGE };
  }

  // Single-use consume stays atomic: exactly one parallel verify can win.
  const consumed = await prisma.otpChallenge.updateMany({
    where: { id: challenge.id, consumedAt: null },
    data: { consumedAt: new Date() },
  });
  if (consumed.count !== 1) {
    return { ok: false, message: GENERIC_OTP_MESSAGE };
  }
  return { ok: true };
}

const sendOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10, "Enter a valid Indian mobile number")
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid Indian mobile number"),
});

const verifyOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10)
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid Indian mobile number"), 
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
// Auth limiters fail closed on a store error (503), never open.
const sendOtpIpLimiter = rateLimit({
  prefix: "auth_send_otp_ip",
  max: 15,
  windowMs: 10 * 60 * 1000,
  failClosed: true,
});
const verifyOtpIpLimiter = rateLimit({
  prefix: "auth_verify_otp_ip",
  max: 25,
  windowMs: 10 * 60 * 1000,
  failClosed: true,
});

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
        result.channel === "whatsapp" ? "OTP sent via WhatsApp" : "OTP sent successfully",
      expiresInSeconds: 300,
    });
  } catch (error: any) {
    return sendAuthError(res, error);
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
            fullName: fullName || "Fixilex Member",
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
        return res
          .status(500)
          .json({ success: false, requestId: requestIdOf(res), message: "Internal server error" });
      }
    } else if (
      fullName &&
      (!user.fullName ||
        user.fullName === "QuickFix Member" ||
        user.fullName === "KaptonLab Member" ||
        user.fullName === "Fixilex Member")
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
        // Portal ceiling is baked into the claim as well as enforced
        // against the DB role on every request.
        role: "CUSTOMER",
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
        role: "CUSTOMER",
        addresses: user.addresses,
      },
    });
  } catch (error: any) {
    return sendAuthError(res, error);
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
    return sendAuthError(res, error);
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

    // Report the portal-capped effective role, not the raw DB role.
    return res.json({ success: true, user: { ...user, role: req.user!.role } });
  } catch (error: any) {
    return sendAuthError(res, error);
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
        role: req.user!.role,
      },
    });
  } catch (error: any) {
    if (error?.code === "P2002") {
      return res.status(409).json({ success: false, message: "Email address is already linked to another account" });
    }
    return sendAuthError(res, error);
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
    return sendAuthError(res, error);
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
    return sendAuthError(res, error);
  }
});

// ---------------------------------------------------------------------------
// Staff (Technician & Admin) Restricted Login
// ---------------------------------------------------------------------------
const staffSendOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10, "Enter a valid Indian mobile number")
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid Indian mobile number"),
  portal: z.enum(["TECHNICIAN", "ADMIN"]),
});

const staffVerifyOtpSchema = z.object({
  phoneNumber: z
    .string()
    .trim()
    .min(10)
    .max(20)
    .refine(isValidPhoneInput, "Enter a valid Indian mobile number"),
  otp: z.string().trim().regex(/^\d{6}$/, "OTP must be 6 digits"),
  portal: z.enum(["TECHNICIAN", "ADMIN"]),
});

function isAuthorizedForPortal(role: string, portal: "TECHNICIAN" | "ADMIN"): boolean {
  if (portal === "ADMIN") return role === "ADMIN";
  return role === "TECHNICIAN" || role === "ADMIN";
}

// POST /api/auth/staff/send-otp
// Uniform response whether or not the number is registered/eligible, is
// rate-limited, or the provider is down: this endpoint must not be a staff
// enumeration oracle. An OTP is only actually issued to eligible staff.
// (Residual: response timing still differs when a real dispatch happens.)
authRouter.post("/staff/send-otp", sendOtpIpLimiter, async (req: Request, res: Response) => {
  const uniformResponse = () =>
    res.json({
      success: true,
      message: "If this number is eligible for staff access, an OTP has been sent.",
      expiresInSeconds: 300,
    });
  try {
    const { phoneNumber, portal } = staffSendOtpSchema.parse(req.body);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
    });

    if (user && user.isVerified && isAuthorizedForPortal(user.role, portal)) {
      try {
        await issueOtpChallenge(user.phoneNumber, portal);
      } catch {
        console.error("Staff OTP issuance failed (details withheld from client)");
      }
    }
    return uniformResponse();
  } catch (error: any) {
    // Validation errors reveal only the submitted format, not registration.
    if (error instanceof z.ZodError) return sendAuthError(res, error);
    console.error("Staff OTP request failed (details withheld from client)");
    return uniformResponse();
  }
});

// POST /api/auth/staff/verify-otp
// Ineligible numbers and wrong/expired OTPs get the identical generic
// error, so verify is not an enumeration oracle either.
authRouter.post("/staff/verify-otp", verifyOtpIpLimiter, async (req: Request, res: Response) => {
  try {
    const { phoneNumber, otp, portal } = staffVerifyOtpSchema.parse(req.body);
    const user = await prisma.user.findFirst({
      where: { phoneNumber: { in: phoneCandidates(phoneNumber) } },
    });

    if (!user || !user.isVerified || !isAuthorizedForPortal(user.role, portal)) {
      return res.status(400).json({ success: false, message: GENERIC_OTP_MESSAGE });
    }

    const check = await verifyOtpChallenge(user.phoneNumber, otp, portal);
    if (!check.ok) {
      return res.status(400).json({ success: false, message: GENERIC_OTP_MESSAGE });
    }

    const token = jwt.sign(
      {
        userId: user.id,
        phoneNumber: user.phoneNumber,
        // Portal is the role ceiling: an ADMIN using the TECHNICIAN portal
        // gets a TECHNICIAN token. Staff tokens live 7 days, not 30.
        role: portal,
        portal,
        tokenVersion: user.tokenVersion,
      },
      getJwtSecret(),
      { algorithm: "HS256", expiresIn: "7d" }
    );

    return res.json({
      success: true,
      token,
      user: {
        id: user.id,
        phoneNumber: user.phoneNumber,
        fullName: user.fullName,
        email: user.email,
        role: portal,
      },
    });
  } catch (error: any) {
    return sendAuthError(res, error);
  }
});

// NOTE: staff direct-login (phone-number-only token issuance) was deleted
// entirely. Staff authentication is OTP-only; there is no flag to revive it.

