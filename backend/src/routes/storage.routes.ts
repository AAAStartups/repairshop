import crypto from "node:crypto";
import { Router, Request, Response } from "express";
import { z } from "zod";
import { optionalAuthenticate } from "../middleware/auth.js";
import { rateLimit } from "../middleware/rateLimit.js";

export const storageRouter = Router();

const SUPABASE_URL = process.env.SUPABASE_URL || "https://alenvqljzoobubcpsuxa.supabase.co";
const BUCKET_NAME = "device-photos";
const MAX_IMAGE_BYTES = 5 * 1024 * 1024; // 5 MB max decoded size
const SIGNED_URL_TTL_SEC = 3600; // 1 hour for private signed URLs

const ALLOWED_IMAGE_MIME = new Set(["image/jpeg", "image/jpg", "image/png", "image/webp"]);

const uploadLimiter = rateLimit({
  prefix: "storage_upload_ip",
  max: 15,
  windowMs: 10 * 60 * 1000,
});

const uploadSchema = z.object({
  fileName: z.string().optional(),
  fileData: z.string().min(1, "fileData (base64) is required"),
  contentType: z
    .string()
    .default("image/jpeg")
    .refine((v) => ALLOWED_IMAGE_MIME.has(v.toLowerCase()), "Only JPEG, PNG, or WEBP images are allowed"),
});

function getCloudinaryConfig(): { cloudName: string; apiKey: string; apiSecret: string } | null {
  if (process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY && process.env.CLOUDINARY_API_SECRET) {
    return {
      cloudName: process.env.CLOUDINARY_CLOUD_NAME,
      apiKey: process.env.CLOUDINARY_API_KEY,
      apiSecret: process.env.CLOUDINARY_API_SECRET,
    };
  }
  const url = process.env.CLOUDINARY_URL;
  if (url) {
    const match = url.match(/^cloudinary:\/\/([^:]+):([^@]+)@(.+)$/);
    if (match) {
      return { apiKey: match[1], apiSecret: match[2], cloudName: match[3] };
    }
  }
  return null;
}

function signCloudinaryParams(params: Record<string, string | number>, apiSecret: string): string {
  const sorted = Object.keys(params)
    .sort()
    .map((k) => `${k}=${params[k]}`)
    .join("&");
  return crypto.createHash("sha1").update(`${sorted}${apiSecret}`).digest("hex");
}

// POST /api/storage/upload - Upload diagnostic image to Cloudinary (with Supabase fallback)
storageRouter.post("/upload", optionalAuthenticate, uploadLimiter, async (req: Request, res: Response) => {
  try {
    const { fileData, contentType } = uploadSchema.parse(req.body);
    const safeMime = contentType.toLowerCase();
    const base64Data = fileData.replace(/^data:image\/\w+;base64,/, "");
    const buffer = Buffer.from(base64Data, "base64");

    if (buffer.length === 0 || buffer.length > MAX_IMAGE_BYTES) {
      return res.status(400).json({
        success: false,
        message: "Image must be non-empty and under 5 MB.",
      });
    }

    const ext = safeMime.includes("png") ? "png" : safeMime.includes("webp") ? "webp" : "jpg";
    const uniqueName = `device_${Date.now()}_${crypto.randomBytes(6).toString("hex")}.${ext}`;

    // 1. Primary: Cloudinary REST Upload (Worker + Node compatible)
    const cloudCfg = getCloudinaryConfig();
    if (cloudCfg) {
      const usePrivate = process.env.CLOUDINARY_PRIVATE_UPLOADS === "true";
      const timestamp = Math.floor(Date.now() / 1000);
      const publicId = uniqueName.replace(/\.[^/.]+$/, "");
      const signParams: Record<string, string | number> = {
        folder: "quickfix_devices",
        public_id: publicId,
        timestamp,
        ...(usePrivate ? { type: "authenticated" } : {}),
      };
      const signature = signCloudinaryParams(signParams, cloudCfg.apiSecret);

      const form = new URLSearchParams();
      form.set("file", `data:${safeMime};base64,${base64Data}`);
      form.set("api_key", cloudCfg.apiKey);
      form.set("timestamp", String(timestamp));
      form.set("folder", "quickfix_devices");
      form.set("public_id", publicId);
      form.set("signature", signature);
      if (usePrivate) form.set("type", "authenticated");

      const clResp = await fetch(`https://api.cloudinary.com/v1_1/${cloudCfg.cloudName}/image/upload`, {
        method: "POST",
        headers: { "Content-Type": "application/x-www-form-urlencoded" },
        body: form.toString(),
      });

      if (!clResp.ok) {
        const errText = await clResp.text();
        return res.status(clResp.status).json({
          success: false,
          message: `Cloudinary upload failed: ${errText}`,
        });
      }

      const uploadResult = (await clResp.json()) as { secure_url: string; public_id: string };
      return res.json({
        success: true,
        provider: "cloudinary",
        visibility: usePrivate ? "private_signed" : "public",
        message: "Photo uploaded to Cloudinary successfully",
        fileName: uniqueName,
        url: uploadResult.secure_url,
        publicId: uploadResult.public_id,
      });
    }

    // 2. Secondary fallback: Supabase Storage
    const supabaseServiceKey = process.env.SUPABASE_SERVICE_ROLE_KEY || "";
    const supabaseUrl = process.env.SUPABASE_URL || SUPABASE_URL;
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
      const errText = await response.text();
      return res.status(response.status).json({
        success: false,
        message: `Failed to upload to cloud storage: ${errText}`,
      });
    }

    const usePrivateBucket = process.env.SUPABASE_PRIVATE_BUCKET === "true";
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
      if (signResp.ok) {
        const signJson = (await signResp.json()) as { signedURL?: string };
        if (signJson.signedURL) {
          finalUrl = `${supabaseUrl}/storage/v1${signJson.signedURL}`;
        }
      }
    }

    return res.json({
      success: true,
      provider: "supabase",
      visibility: usePrivateBucket ? "private_signed" : "public",
      message: "Photo uploaded to cloud storage successfully",
      fileName: uniqueName,
      url: finalUrl,
    });
  } catch (error: any) {
    return res.status(400).json({
      success: false,
      message: error.errors?.[0]?.message || error.message,
    });
  }
});
