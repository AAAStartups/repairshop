import crypto from "node:crypto";
import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import { authenticate, AuthenticatedRequest } from "../middleware/auth.js";
import { getClientIp, rateLimit } from "../middleware/rateLimit.js";
import { writeAuditLog } from "../lib/audit.js";

export const storageRouter = Router();

const BUCKET_NAME = "device-photos";
const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MB max decoded size
const SIGNED_URL_TTL_SEC = 3600; // 1 hour for private Supabase signed URLs
const MAX_UPLOADS_PER_USER_PER_DAY = 20;

const ALLOWED_IMAGE_MIME = new Set(["image/jpeg", "image/jpg", "image/png", "image/webp"]);

const uploadIpLimiter = rateLimit({
  prefix: "storage_upload_ip",
  max: 30,
  windowMs: 10 * 60 * 1000,
});
const uploadUserLimiter = rateLimit({
  prefix: "storage_upload_user",
  max: 30,
  windowMs: 10 * 60 * 1000,
  keyFn: (req) => (req as AuthenticatedRequest).user?.userId || getClientIp(req),
});

const uploadSchema = z.object({
  fileName: z.string().max(120).optional(),
  // ~6.7M base64 chars encode 5 MB; cap before decoding.
  fileData: z.string().min(1, "fileData (base64) is required").max(7_000_000, "Image is too large"),
  contentType: z
    .string()
    .default("image/jpeg")
    .refine((v) => ALLOWED_IMAGE_MIME.has(v.toLowerCase()), "Only JPEG, PNG, or WEBP images are allowed"),
});

function handleRouteError(res: Response, error: unknown, context: string) {
  if (error instanceof z.ZodError) {
    return res
      .status(400)
      .json({ success: false, message: error.errors[0]?.message || "Invalid request" });
  }
  console.error(`[storage] ${context} failed`, error);
  return res
    .status(500)
    .json({ success: false, message: "Something went wrong. Please try again." });
}

function getCloudinaryConfig(): { cloudName: string; apiKey: string; apiSecret: string } | null {
  const cloudName = process.env.CLOUDINARY_CLOUD_NAME?.trim();
  const apiKey = process.env.CLOUDINARY_API_KEY?.trim();
  const apiSecret = process.env.CLOUDINARY_API_SECRET?.trim();
  if (cloudName && apiKey && apiSecret) {
    return { cloudName, apiKey, apiSecret };
  }
  const url = process.env.CLOUDINARY_URL?.trim();
  if (url) {
    const match = url.match(/^cloudinary:\/\/([^:]+):([^@]+)@([^\s/?#]+)/);
    if (match) {
      return { apiKey: match[1].trim(), apiSecret: match[2].trim(), cloudName: match[3].trim() };
    }
  }
  return null;
}

function detectImageType(buffer: Buffer): { mime: string; ext: "jpg" | "png" | "webp" } | null {
  if (buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return { mime: "image/jpeg", ext: "jpg" };
  }
  if (
    buffer.length >= 8 &&
    buffer[0] === 0x89 &&
    buffer[1] === 0x50 &&
    buffer[2] === 0x4e &&
    buffer[3] === 0x47 &&
    buffer[4] === 0x0d &&
    buffer[5] === 0x0a &&
    buffer[6] === 0x1a &&
    buffer[7] === 0x0a
  ) {
    return { mime: "image/png", ext: "png" };
  }
  if (
    buffer.length >= 12 &&
    buffer.subarray(0, 4).toString("ascii") === "RIFF" &&
    buffer.subarray(8, 12).toString("ascii") === "WEBP"
  ) {
    return { mime: "image/webp", ext: "webp" };
  }
  return null;
}

function signCloudinaryDeliveryUrl(secureUrl: string, apiSecret: string): string {
  if (!secureUrl || secureUrl.includes("/s--")) return secureUrl;
  const marker = "/image/authenticated/";
  const idx = secureUrl.indexOf(marker);
  if (idx === -1) return secureUrl;
  const after = secureUrl.slice(idx + marker.length);
  const digest = crypto.createHash("sha1").update(`${after}${apiSecret}`).digest("base64");
  const sig = digest.replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "").slice(0, 8);
  return `${secureUrl.slice(0, idx + marker.length)}s--${sig}--/${after}`;
}

function signCloudinaryParams(params: Record<string, string | number>, apiSecret: string): string {
  const sorted = Object.keys(params)
    .sort()
    .map((k) => `${k}=${params[k]}`)
    .join("&");
  return crypto.createHash("sha1").update(`${sorted}${apiSecret}`).digest("hex");
}

// Private by default: uploads are authenticated/signed unless an operator
// explicitly opts into public delivery with the *_PUBLIC_* flag.
function cloudinaryIsPrivate(): boolean {
  return process.env.CLOUDINARY_PUBLIC_UPLOADS !== "true";
}
function supabaseIsPrivate(): boolean {
  return process.env.SUPABASE_PUBLIC_BUCKET !== "true";
}

// POST /api/storage/upload - Authenticated diagnostic image upload.
// Ownership is recorded in the Upload table; per-user daily quota applies.
storageRouter.post(
  "/upload",
  authenticate,
  uploadIpLimiter,
  uploadUserLimiter,
  async (req: AuthenticatedRequest, res: Response) => {
    try {
      const userId = req.user!.userId;
      const { fileData, contentType } = uploadSchema.parse(req.body);

      const startOfDayUtc = new Date();
      startOfDayUtc.setUTCHours(0, 0, 0, 0);
      const todaysUploads = await prisma.upload.count({
        where: { userId, createdAt: { gte: startOfDayUtc } },
      });
      if (todaysUploads >= MAX_UPLOADS_PER_USER_PER_DAY) {
        return res.status(429).json({
          success: false,
          message: "Daily photo upload limit reached. Please try again tomorrow.",
        });
      }

      const base64Data = fileData
        .trim()
        .replace(/^data:image\/[a-zA-Z0-9.+-]+;base64,/i, "")
        .replace(/\s+/g, "");
      const buffer = Buffer.from(base64Data, "base64");

      if (buffer.length === 0 || buffer.length > MAX_IMAGE_BYTES) {
        return res.status(400).json({
          success: false,
          message: "Image must be non-empty and under 5 MB.",
        });
      }

      const detected = detectImageType(buffer);
      if (!detected) {
        return res.status(400).json({
          success: false,
          message: "Invalid or corrupted image content. Only real JPEG, PNG, or WEBP files are allowed.",
        });
      }
      const safeMime = detected.mime || contentType.toLowerCase();
      const ext = detected.ext;
      const uniqueName = `device_${Date.now()}_${crypto.randomBytes(6).toString("hex")}.${ext}`;

      // 1. Primary: Cloudinary REST Upload (Worker + Node compatible).
      // EXIF/profile stripping: no image library (e.g. sharp) is in
      // package.json, so we request Cloudinary's strip-profile incoming
      // transformation. This is partial until verified against the live
      // Cloudinary account settings (strict transformations may reject it).
      const cloudCfg = getCloudinaryConfig();
      if (cloudCfg) {
        const usePrivate = cloudinaryIsPrivate();
        const timestamp = Math.floor(Date.now() / 1000);
        const publicId = uniqueName.replace(/\.[^/.]+$/, "");
        const signParams: Record<string, string | number> = {
          folder: "fixilex_devices",
          public_id: publicId,
          timestamp,
          transformation: "fl_strip_profile",
          ...(usePrivate ? { type: "authenticated" } : {}),
        };
        const signature = signCloudinaryParams(signParams, cloudCfg.apiSecret);

        const form = new URLSearchParams();
        form.set("file", `data:${safeMime};base64,${base64Data}`);
        form.set("api_key", cloudCfg.apiKey);
        form.set("timestamp", String(timestamp));
        form.set("folder", "fixilex_devices");
        form.set("public_id", publicId);
        form.set("transformation", "fl_strip_profile");
        form.set("signature", signature);
        if (usePrivate) form.set("type", "authenticated");

        const clResp = await fetch(`https://api.cloudinary.com/v1_1/${cloudCfg.cloudName}/image/upload`, {
          method: "POST",
          headers: { "Content-Type": "application/x-www-form-urlencoded" },
          body: form.toString(),
        });

        if (!clResp.ok) {
          console.error("[storage] cloudinary upload failed", { status: clResp.status });
          return res.status(502).json({
            success: false,
            message: "Photo upload failed. Please try again.",
          });
        }

        const uploadResult = (await clResp.json()) as { secure_url: string; public_id: string };
        const finalUrl = usePrivate
          ? signCloudinaryDeliveryUrl(uploadResult.secure_url, cloudCfg.apiSecret)
          : uploadResult.secure_url;
        const record = await prisma.upload.create({
          data: {
            userId,
            provider: "cloudinary",
            publicId: uploadResult.public_id,
            fileName: uniqueName,
            url: finalUrl,
            contentType: safeMime,
            sizeBytes: buffer.length,
            visibility: usePrivate ? "private" : "public",
          },
        });
        return res.json({
          success: true,
          id: record.id,
          uploadId: record.id,
          provider: "cloudinary",
          visibility: usePrivate ? "private_signed" : "public",
          message: "Photo uploaded to Cloudinary successfully",
          fileName: uniqueName,
          url: finalUrl,
          publicId: uploadResult.public_id,
        });
      }

      // 2. Secondary fallback: Supabase Storage (private bucket + short-lived
      // signed URL by default; EXIF is NOT stripped on this path).
      const supabaseServiceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || "").trim();
      const supabaseUrl = (process.env.SUPABASE_URL || "").trim().replace(/\/+$/, "");
      if (!supabaseServiceKey || !supabaseUrl) {
        return res.status(503).json({
          success: false,
          message: "Photo storage provider is not configured on the server.",
        });
      }
      const uploadUrl = `${supabaseUrl}/storage/v1/object/${BUCKET_NAME}/${uniqueName}`;
      const response = await fetch(uploadUrl, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${supabaseServiceKey}`,
          apikey: supabaseServiceKey,
          "Content-Type": safeMime,
        },
        body: buffer,
      });

      if (!response.ok) {
        console.error("[storage] supabase upload failed", { status: response.status });
        return res.status(502).json({
          success: false,
          message: "Photo upload failed. Please try again.",
        });
      }

      const usePrivateBucket = supabaseIsPrivate();
      let finalUrl = `${supabaseUrl}/storage/v1/object/public/${BUCKET_NAME}/${uniqueName}`;

      if (usePrivateBucket) {
        const signResp = await fetch(`${supabaseUrl}/storage/v1/object/sign/${BUCKET_NAME}/${uniqueName}`, {
          method: "POST",
          headers: {
            Authorization: `Bearer ${supabaseServiceKey}`,
            apikey: supabaseServiceKey,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ expiresIn: SIGNED_URL_TTL_SEC }),
        });
        const signJson = signResp.ok
          ? ((await signResp.json()) as { signedURL?: string })
          : null;
        if (!signJson?.signedURL) {
          // Never fall back to a public URL for a private upload.
          console.error("[storage] supabase signing failed", { status: signResp.status });
          return res.status(502).json({
            success: false,
            message: "Photo upload failed. Please try again.",
          });
        }
        finalUrl = `${supabaseUrl}/storage/v1${signJson.signedURL}`;
      }

      const record = await prisma.upload.create({
        data: {
          userId,
          provider: "supabase",
          publicId: uniqueName,
          fileName: uniqueName,
          url: finalUrl,
          contentType: safeMime,
          sizeBytes: buffer.length,
          visibility: usePrivateBucket ? "private" : "public",
        },
      });
      return res.json({
        success: true,
        id: record.id,
        uploadId: record.id,
        provider: "supabase",
        visibility: usePrivateBucket ? "private_signed" : "public",
        ...(usePrivateBucket ? { expiresInSec: SIGNED_URL_TTL_SEC } : {}),
        message: "Photo uploaded to cloud storage successfully",
        fileName: uniqueName,
        url: finalUrl,
      });
    } catch (error) {
      return handleRouteError(res, error, "upload");
    }
  }
);

// GET /api/storage/:id/url - Fresh signed URL for the owner or an admin.
// Use this instead of persisting signed URLs, which expire.
storageRouter.get("/:id/url", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const upload = await prisma.upload.findUnique({ where: { id: req.params.id } });
    if (!upload || (req.user!.role !== "ADMIN" && upload.userId !== req.user!.userId)) {
      return res.status(404).json({ success: false, message: "Upload not found" });
    }

    if (upload.provider === "supabase" && upload.visibility === "private" && upload.publicId) {
      const supabaseServiceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || "").trim();
      const supabaseUrl = (process.env.SUPABASE_URL || "").trim().replace(/\/+$/, "");
      if (!supabaseServiceKey || !supabaseUrl) {
        return res.status(503).json({
          success: false,
          message: "Photo storage provider is not configured on the server.",
        });
      }
      const signResp = await fetch(
        `${supabaseUrl}/storage/v1/object/sign/${BUCKET_NAME}/${upload.publicId}`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${supabaseServiceKey}`,
            apikey: supabaseServiceKey,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({ expiresIn: SIGNED_URL_TTL_SEC }),
        }
      );
      const signJson = signResp.ok
        ? ((await signResp.json()) as { signedURL?: string })
        : null;
      if (!signJson?.signedURL) {
        console.error("[storage] supabase re-sign failed", { status: signResp.status });
        return res.status(502).json({
          success: false,
          message: "Could not load photo. Please try again.",
        });
      }
      return res.json({
        success: true,
        id: upload.id,
        url: `${supabaseUrl}/storage/v1${signJson.signedURL}`,
        expiresInSec: SIGNED_URL_TTL_SEC,
      });
    }

    // Cloudinary authenticated URLs are signed but do not expire under the
    // current delivery scheme; the stored URL is returned as-is. Rotating
    // to expiring delivery tokens is a provider-side follow-up.
    return res.json({ success: true, id: upload.id, url: upload.url });
  } catch (error) {
    return handleRouteError(res, error, "signed url");
  }
});

// DELETE /api/storage/:id - Owner or admin deletes the upload record and,
// best-effort, the provider object.
storageRouter.delete("/:id", authenticate, async (req: AuthenticatedRequest, res: Response) => {
  try {
    const upload = await prisma.upload.findUnique({ where: { id: req.params.id } });
    if (!upload || (req.user!.role !== "ADMIN" && upload.userId !== req.user!.userId)) {
      return res.status(404).json({ success: false, message: "Upload not found" });
    }

    let providerDeleted = false;
    try {
      if (upload.provider === "cloudinary" && upload.publicId) {
        const cloudCfg = getCloudinaryConfig();
        if (cloudCfg) {
          const timestamp = Math.floor(Date.now() / 1000);
          const signParams: Record<string, string | number> = {
            public_id: upload.publicId,
            timestamp,
            ...(upload.visibility === "private" ? { type: "authenticated" } : {}),
          };
          const form = new URLSearchParams();
          form.set("public_id", upload.publicId);
          form.set("api_key", cloudCfg.apiKey);
          form.set("timestamp", String(timestamp));
          if (upload.visibility === "private") form.set("type", "authenticated");
          form.set("signature", signCloudinaryParams(signParams, cloudCfg.apiSecret));
          const resp = await fetch(
            `https://api.cloudinary.com/v1_1/${cloudCfg.cloudName}/image/destroy`,
            {
              method: "POST",
              headers: { "Content-Type": "application/x-www-form-urlencoded" },
              body: form.toString(),
            }
          );
          providerDeleted = resp.ok;
          if (!resp.ok) console.error("[storage] cloudinary destroy failed", { status: resp.status });
        }
      } else if (upload.provider === "supabase" && upload.publicId) {
        const supabaseServiceKey = (process.env.SUPABASE_SERVICE_ROLE_KEY || "").trim();
        const supabaseUrl = (process.env.SUPABASE_URL || "").trim().replace(/\/+$/, "");
        if (supabaseServiceKey && supabaseUrl) {
          const resp = await fetch(
            `${supabaseUrl}/storage/v1/object/${BUCKET_NAME}/${upload.publicId}`,
            {
              method: "DELETE",
              headers: {
                Authorization: `Bearer ${supabaseServiceKey}`,
                apikey: supabaseServiceKey,
              },
            }
          );
          providerDeleted = resp.ok;
          if (!resp.ok) console.error("[storage] supabase delete failed", { status: resp.status });
        }
      }
    } catch (error) {
      console.error("[storage] provider delete failed", error);
    }

    await prisma.upload.delete({ where: { id: upload.id } });
    await writeAuditLog({
      actorId: req.user!.userId,
      actorRole: req.user!.role,
      action: "storage.delete",
      entity: "Upload",
      entityId: upload.id,
      metadata: { provider: upload.provider, providerDeleted },
    });

    return res.json({ success: true, message: "Photo deleted", providerDeleted });
  } catch (error) {
    return handleRouteError(res, error, "delete upload");
  }
});

