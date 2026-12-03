import crypto from "node:crypto";
import { Router, Request, Response } from "express";
import { z } from "zod";
import { v2 as cloudinary } from "cloudinary";
import { optionalAuthenticate } from "../middleware/auth.js";
import { rateLimit } from "../middleware/rateLimit.js";

export const storageRouter = Router();

// Configure Cloudinary if credentials are present
if (process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY && process.env.CLOUDINARY_API_SECRET) {
  cloudinary.config({
    cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
    api_key: process.env.CLOUDINARY_API_KEY,
    api_secret: process.env.CLOUDINARY_API_SECRET,
    secure: true,
  });
} else if (process.env.CLOUDINARY_URL) {
  cloudinary.config({ secure: true });
}

const SUPABASE_URL = process.env.SUPABASE_URL || "https://alenvqljzoobubcpsuxa.supabase.co";
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || "";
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

    // 1. Primary: Cloudinary Storage
    const hasCloudinary = Boolean(
      process.env.CLOUDINARY_URL || (process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY)
    );

    if (hasCloudinary) {
      const usePrivate = process.env.CLOUDINARY_PRIVATE_UPLOADS === "true";
      const dataUri = `data:${safeMime};base64,${base64Data}`;
      const uploadResult = await cloudinary.uploader.upload(dataUri, {
        folder: "quickfix_devices",
        public_id: uniqueName.replace(/\.[^/.]+$/, ""),
        resource_type: "image",
        type: usePrivate ? "authenticated" : "upload",
      });

      const deliveryUrl = usePrivate
        ? cloudinary.url(uploadResult.public_id, {
            resource_type: "image",
            type: "authenticated",
            sign_url: true,
            secure: true,
            expires_at: Math.floor(Date.now() / 1000) + SIGNED_URL_TTL_SEC,
          })
        : uploadResult.secure_url;

      return res.json({
        success: true,
        provider: "cloudinary",
        visibility: usePrivate ? "private_signed" : "public",
        message: "Photo uploaded to Cloudinary successfully",
        fileName: uniqueName,
        url: deliveryUrl,
        publicId: uploadResult.public_id,
      });
    }

    // 2. Secondary fallback: Supabase Storage
    const uploadUrl = `${SUPABASE_URL}/storage/v1/object/${BUCKET_NAME}/${uniqueName}`;
    const response = await fetch(uploadUrl, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${SUPABASE_SERVICE_ROLE_KEY}`,
        apikey: SUPABASE_SERVICE_ROLE_KEY,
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
    let finalUrl = `${SUPABASE_URL}/storage/v1/object/public/${BUCKET_NAME}/${uniqueName}`;

    if (usePrivateBucket) {
      const signResp = await fetch(`${SUPABASE_URL}/storage/v1/object/sign/${BUCKET_NAME}/${uniqueName}`, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${SUPABASE_SERVICE_ROLE_KEY}`,
          apikey: SUPABASE_SERVICE_ROLE_KEY,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ expiresIn: SIGNED_URL_TTL_SEC }),
      });
      if (signResp.ok) {
        const signJson = (await signResp.json()) as { signedURL?: string };
        if (signJson.signedURL) {
          finalUrl = `${SUPABASE_URL}/storage/v1${signJson.signedURL}`;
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
