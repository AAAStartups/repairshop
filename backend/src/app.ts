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

// CORS (allow configured web origins + mobile/native apps without Origin header)
const DEFAULT_ORIGINS = [
  "https://webapp-two-nu-94.vercel.app",
  "https://quickfix-technician.vercel.app",
  "https://quickfix-admin.vercel.app",
];
const envOrigins = (process.env.ALLOWED_ORIGINS || "")
  .split(",")
  .map((o) => o.trim())
  .filter(Boolean);
const allowedOrigins = new Set([...DEFAULT_ORIGINS, ...envOrigins]);

app.use(
  cors({
    origin: (origin, cb) => {
      if (!origin) return cb(null, true); // mobile/native/curl clients
      if (
        allowedOrigins.has(origin) ||
        origin.startsWith("http://localhost:") ||
        origin.startsWith("http://127.0.0.1:") ||
        origin.endsWith(".vercel.app") ||
        origin.endsWith(".pages.dev")
      ) {
        return cb(null, true);
      }
      return cb(new Error("Origin not allowed by CORS"));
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

// Global Error Handler (avoid leaking stack traces in production + report to Sentry/logs)
app.use((err: Error, req: Request, res: Response, _next: NextFunction) => {
  const isProd = process.env.NODE_ENV === "production";
  const requestId = res.getHeader("X-Request-Id")?.toString();
  void reportBackendError(err, { requestId, method: req.method, path: req.originalUrl });
  res.status(500).json({
    success: false,
    requestId,
    message: isProd ? "Internal server error" : err.message,
  });
});
