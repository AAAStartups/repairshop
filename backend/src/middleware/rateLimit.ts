import { NextFunction, Request, Response } from "express";
import { prisma } from "../db.js";

interface RateLimitOptions {
  /** Logical bucket prefix, e.g. "auth_send_otp" */
  prefix: string;
  /** Maximum requests allowed within windowMs */
  max: number;
  /** Sliding/fixed window duration in milliseconds */
  windowMs: number;
  /** Optional custom key suffix; defaults to trusted client IP */
  keyFn?: (req: Request) => string;
}

export function getClientIp(req: Request): string {
  // On Cloudflare Workers / Proxies, cf-connecting-ip is set by the edge and cannot be spoofed by clients
  const cfIp = req.headers["cf-connecting-ip"];
  if (typeof cfIp === "string" && cfIp.trim()) {
    return cfIp.trim();
  }
  if (Array.isArray(cfIp) && cfIp.length > 0 && cfIp[0].trim()) {
    return cfIp[0].trim();
  }

  const xff = req.headers["x-forwarded-for"];
  if (typeof xff === "string" && xff.trim()) {
    return xff.split(",")[0].trim();
  }
  if (Array.isArray(xff) && xff.length > 0 && xff[0].trim()) {
    return xff[0].split(",")[0].trim();
  }
  return req.ip || req.socket?.remoteAddress || "unknown";
}

async function incrementUpstash(key: string, windowMs: number): Promise<{ count: number; ttlMs: number } | null> {
  const url = process.env.UPSTASH_REDIS_REST_URL;
  const token = process.env.UPSTASH_REDIS_REST_TOKEN;
  if (!url || !token) return null;

  try {
    const resp = await fetch(`${url.replace(/\/+$/, "")}/pipeline`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify([
        ["INCR", key],
        ["PEXPIRE", key, windowMs, "NX"],
        ["PTTL", key],
      ]),
    });
    if (!resp.ok) return null;
    const data = (await resp.json()) as Array<{ result?: number }>;
    const count = Number(data?.[0]?.result ?? 1);
    const ttlMs = Number(data?.[2]?.result ?? windowMs);
    return { count, ttlMs: ttlMs > 0 ? ttlMs : windowMs };
  } catch {
    return null;
  }
}

async function incrementPostgres(key: string, windowMs: number): Promise<{ count: number; ttlMs: number }> {
  const now = new Date();
  const nextReset = new Date(now.getTime() + windowMs);

  const rows = await prisma.$queryRawUnsafe<Array<{ count: number; resetAt: Date }>>(
    `INSERT INTO "RateLimitBucket" ("key", "count", "resetAt", "updatedAt")
     VALUES ($1, 1, $3, $2)
     ON CONFLICT ("key") DO UPDATE
     SET "count" = CASE WHEN "RateLimitBucket"."resetAt" <= $2 THEN 1 ELSE "RateLimitBucket"."count" + 1 END,
         "resetAt" = CASE WHEN "RateLimitBucket"."resetAt" <= $2 THEN $3 ELSE "RateLimitBucket"."resetAt" END,
         "updatedAt" = $2
     RETURNING "count", "resetAt"`,
    key,
    now,
    nextReset
  );

  const row = rows[0];
  const count = Number(row?.count ?? 1);
  const resetAtMs = row?.resetAt ? new Date(row.resetAt).getTime() : nextReset.getTime();
  return { count, ttlMs: Math.max(1000, resetAtMs - Date.now()) };
}

/**
 * Distributed rate-limiting middleware across serverless instances.
 * Uses Upstash Redis REST when configured, otherwise atomic Supabase PostgreSQL buckets.
 */
export function rateLimit({ prefix, max, windowMs, keyFn }: RateLimitOptions) {
  return async (req: Request, res: Response, next: NextFunction) => {
    try {
      const id = keyFn ? keyFn(req) : getClientIp(req);
      const bucketKey = `rl:${prefix}:${id}`;

      const result = (await incrementUpstash(bucketKey, windowMs)) ?? (await incrementPostgres(bucketKey, windowMs));
      const remaining = Math.max(0, max - result.count);

      res.setHeader("X-RateLimit-Limit", String(max));
      res.setHeader("X-RateLimit-Remaining", String(remaining));

      if (result.count > max) {
        const retryAfterSec = Math.ceil(result.ttlMs / 1000);
        res.setHeader("Retry-After", String(retryAfterSec));
        return res.status(429).json({
          success: false,
          message: `Too many requests. Please try again in ${retryAfterSec} seconds.`,
        });
      }

      return next();
    } catch {
      return next();
    }
  };
}
