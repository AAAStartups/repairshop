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
import { adminRouter } from "./routes/admin.routes.js";

export const app: Application = express();

// Security Headers & Request ID
app.disable("x-powered-by");
app.use((req: Request, res: Response, next: NextFunction) => {
  const reqId = (req.headers["x-request-id"] as string) || crypto.randomBytes(8).toString("hex");
  res.setHeader("X-Request-Id", reqId);
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("X-Frame-Options", "DENY");
  res.setHeader("Referrer-Policy", "strict-origin-when-cross-origin");
  res.setHeader("Strict-Transport-Security", "max-age=31536000; includeSubDomains");
  next();
});

// Explicit CORS origin allowlist (resolved dynamically per request so Worker env secrets work)
const DEFAULT_ALLOWED_ORIGINS = new Set([
  "https://kaptonlab.pages.dev",
  "https://kaptonlab-pro.pages.dev",
  "https://kaptonlab-ops.pages.dev",
  "https://webapp-two-nu-94.vercel.app",
  "https://quickfix-technician.vercel.app",
  "https://quickfix-admin.vercel.app",
]);

function isOriginAllowed(origin: string): boolean {
  if (DEFAULT_ALLOWED_ORIGINS.has(origin)) return true;

  const envOrigins = (process.env.ALLOWED_ORIGINS || "")
    .split(",")
    .map((o) => o.trim())
    .filter(Boolean);
  if (envOrigins.includes(origin)) return true;

  // Allow project Cloudflare Pages preview URLs (<hash>.kaptonlab[-pro|-ops].pages.dev)
  if (/^https:\/\/[a-z0-9-]+\.kaptonlab(-pro|-ops)?\.pages\.dev$/i.test(origin)) {
    return true;
  }

  // Allow localhost in non-production environments (or explicit local dev testing)
  if (origin.startsWith("http://localhost:") || origin.startsWith("http://127.0.0.1:")) {
    return process.env.NODE_ENV !== "production" || process.env.ALLOW_LOCALHOST_CORS === "true";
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

app.use(express.json({ limit: "10mb" }));
app.use(express.urlencoded({ extended: true, limit: "10mb" }));

// Root & Health / DB Readiness Check
app.get("/", (_req: Request, res: Response) => {
  res.json({
    success: true,
    service: "KaptonLab Core API Engine",
    version: "1.0.0",
    health: "/api/health",
  });
});

app.get("/api/health", async (_req: Request, res: Response) => {
  const startedAt = Date.now();
  try {
    await prisma.$queryRawUnsafe("SELECT 1");
    return res.json({
      status: "healthy",
      db: "connected",
      dbLatencyMs: Date.now() - startedAt,
      service: "KaptonLab Core API Engine",
      timestamp: new Date().toISOString(),
      version: "1.0.0",
    });
  } catch {
    return res.status(503).json({
      status: "degraded",
      db: "unreachable",
      service: "KaptonLab Core API Engine",
      timestamp: new Date().toISOString(),
      version: "1.0.0",
    });
  }
});

// Routes
app.use("/api/auth", authRouter);
app.use("/api/catalog", catalogRouter);
app.use("/api/bookings", bookingRouter);
app.use("/api/orders", orderRouter);
app.use("/api/storage", storageRouter);
app.use("/api/admin", adminRouter);

// 404 Handler
app.use((_req: Request, res: Response) => {
  res.status(404).json({ success: false, message: "KaptonLab API route not found" });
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
  const isProd = process.env.NODE_ENV === "production";
  const requestId = res.getHeader("X-Request-Id")?.toString();
  reportBackendError(err, { requestId, method: req.method, path: req.originalUrl });
  return res.status(err.statusCode || 500).json({
    success: false,
    requestId,
    message: isProd ? "Internal server error" : err.message,
  });
});
