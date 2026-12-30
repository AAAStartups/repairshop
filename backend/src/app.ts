import crypto from "node:crypto";
import express, { Application, NextFunction, Request, Response } from "express";
import cors from "cors";
import { prisma } from "./db.js";
import { reportBackendError } from "./monitoring/sentry.js";
import { authRouter } from "./routes/auth.routes.js";
import { catalogRouter } from "./routes/catalog.routes.js";
import { bookingRouter } from "./routes/booking.routes.js";
import { orderRouter } from "./routes/order.routes.js";
import { storageRouter } from "./routes/storage.routes.js";
import { operations } from "./routes/operations.js";
import { adminRouter } from "./routes/admin.routes.js";
import { rateLimit } from "./middleware/rateLimit.js";

export const app: Application = express();

// Security Headers & Request ID
app.disable("x-powered-by");
// Never blanket-trust proxy headers: Express req.ip honours X-Forwarded-For
// only when TRUST_PROXY_HEADERS=true (set exclusively behind Cloudflare or
// an equivalent trusted edge; see middleware/rateLimit.ts). A function is
// used so the Worker, which copies env per-request, is evaluated live.
app.set("trust proxy", () => process.env.TRUST_PROXY_HEADERS === "true");
app.use((req: Request, res: Response, next: NextFunction) => {
  const incoming = req.headers["x-request-id"];
  const reqId =
    typeof incoming === "string" && /^[A-Za-z0-9_-]{1,64}$/.test(incoming)
      ? incoming
      : crypto.randomBytes(8).toString("hex");
  res.setHeader("X-Request-Id", reqId);
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("Referrer-Policy", "strict-origin-when-cross-origin");
  res.setHeader("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
  next();
});

// Explicit CORS origin allowlist (resolved dynamically per request so Worker env secrets work)
const DEFAULT_ALLOWED_ORIGINS = new Set([
  "https://fixilex.in",
  "https://www.fixilex.in",
  "https://fixilex.com",
  "https://www.fixilex.com",
  "https://kaptonlab.pages.dev",
  "https://kaptonlab-pro.pages.dev",
  "https://kaptonlab-ops.pages.dev",
  "https://webapp-two-nu-94.vercel.app",
  "https://quickfix-technician.vercel.app",
  "https://quickfix-admin.vercel.app",
]);

function isOriginAllowed(origin: string): boolean {
  if (DEFAULT_ALLOWED_ORIGINS.has(origin)) return true;

  // Exact origins only, from CORS_ORIGINS (ALLOWED_ORIGINS kept as a legacy
  // alias). No wildcard/preview-subdomain trust: a Pages preview origin must
  // be listed explicitly if it is ever needed.
  const envOrigins = `${process.env.CORS_ORIGINS || ""},${process.env.ALLOWED_ORIGINS || ""}`
    .split(",")
    .map((o) => o.trim())
    .filter(Boolean);
  if (envOrigins.includes(origin)) return true;

  // Localhost only in explicit development/test, never in production or an
  // unknown environment.
  if (origin.startsWith("http://localhost:") || origin.startsWith("http://127.0.0.1:")) {
    return process.env.NODE_ENV === "development" || process.env.NODE_ENV === "test";
  }

  return false;
}

class CorsOriginError extends Error {
  statusCode = 403;
}

app.use(
  cors({
    origin: (origin, cb) => {
      if (!origin) return cb(null, true); // Native iOS/Android/CLI clients without Origin
      if (isOriginAllowed(origin)) return cb(null, true);
      return cb(new CorsOriginError("Origin not allowed by CORS"));
    },
  })
);

// Photo upload is base64 JSON (5 MB decoded image => ~6.7 MB encoded), so
// that one route keeps an 8 MB parser, mounted first; every other route is
// capped at 1 MB. The Worker entry enforces the same split pre-parse.
app.use("/api/storage/upload", express.json({ limit: "8mb" }));
app.use(express.json({ limit: "1mb" }));
app.use(express.urlencoded({ extended: true, limit: "1mb" }));

// Root & Health / DB Readiness Check
app.get("/", (_req: Request, res: Response) => {
  res.json({
    success: true,
    service: "Fixilex Core API Engine",
    version: "1.0.0",
    health: "/api/health",
  });
});

// Health DB probe is cached for 30s and concurrent probes share one query,
// so unauthenticated health traffic cannot drive a DB query per request.
let healthCache: { ok: boolean; latencyMs: number; checkedAt: number } | null = null;
let healthInFlight: Promise<{ ok: boolean; latencyMs: number }> | null = null;

async function probeDb(): Promise<{ ok: boolean; latencyMs: number }> {
  if (healthCache && Date.now() - healthCache.checkedAt < 30_000) {
    return healthCache;
  }
  if (!healthInFlight) {
    healthInFlight = (async () => {
      const startedAt = Date.now();
      try {
        await prisma.$queryRawUnsafe("SELECT 1");
        return { ok: true, latencyMs: Date.now() - startedAt };
      } catch {
        return { ok: false, latencyMs: Date.now() - startedAt };
      }
    })().then((result) => {
      healthCache = { ...result, checkedAt: Date.now() };
      healthInFlight = null;
      return result;
    });
  }
  return healthInFlight;
}

app.get("/api/health", async (_req: Request, res: Response) => {
  const probe = await probeDb();
  if (probe.ok) {
    return res.json({
      status: "healthy",
      db: "connected",
      dbLatencyMs: probe.latencyMs,
      service: "Fixilex Core API Engine",
      timestamp: new Date().toISOString(),
      version: "1.0.0",
    });
  }
  return res.status(503).json({
    status: "degraded",
    db: "unreachable",
    service: "Fixilex Core API Engine",
    timestamp: new Date().toISOString(),
    version: "1.0.0",
  });
});

// Generous global limiter for every API route (root/health above are cheap
// and cached). Stricter per-route auth/OTP/upload limiters still apply on
// top. Fails open on store error by design; auth limiters fail closed.
app.use("/api", rateLimit({ prefix: "global_ip", max: 300, windowMs: 60 * 1000 }));

// Routes
app.use("/api/auth", authRouter);
app.use("/api/catalog", catalogRouter);
app.use("/api/bookings", bookingRouter);
app.use("/api/orders", orderRouter);
app.use("/api/storage", storageRouter);
app.use("/api/admin", adminRouter);
app.use("/api/ops", operations);

// 404 Handler
app.use((_req: Request, res: Response) => {
  res.status(404).json({ success: false, message: "Fixilex API route not found" });
});

// Global Error Handler (handles CORS 403 cleanly, avoids leaking stack traces in prod, reports to Sentry)
app.use((err: Error & { statusCode?: number; type?: string }, req: Request, res: Response, next: NextFunction) => {
  if (res.headersSent) {
    return next(err);
  }
  if (err instanceof CorsOriginError || err.statusCode === 403) {
    return res.status(403).json({ success: false, message: "Origin not allowed by CORS" });
  }
  if (err instanceof SyntaxError || err.type === "entity.parse.failed") {
    return res.status(400).json({ success: false, message: "Malformed JSON request body" });
  }
  const requestId = res.getHeader("X-Request-Id")?.toString();
  if (err.type === "entity.too.large") {
    return res.status(413).json({ success: false, requestId, message: "Payload too large" });
  }
  // Verbose errors only in explicit development/test. Production and any
  // unknown environment get a generic message plus the requestId; the real
  // error goes to Sentry/logs, never to the client.
  const verbose = process.env.NODE_ENV === "development" || process.env.NODE_ENV === "test";
  reportBackendError(err, { requestId, method: req.method, path: req.originalUrl });
  const status = err.statusCode && err.statusCode >= 400 && err.statusCode < 600 ? err.statusCode : 500;
  return res.status(status).json({
    success: false,
    requestId,
    message: verbose ? err.message : status < 500 ? "Request failed" : "Internal server error",
  });
});
