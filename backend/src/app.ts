import express, { Application, NextFunction, Request, Response } from "express";
import cors from "cors";
import { authRouter } from "./routes/auth.routes.js";
import { catalogRouter } from "./routes/catalog.routes.js";
import { bookingRouter } from "./routes/booking.routes.js";
import { orderRouter } from "./routes/order.routes.js";
import { storageRouter } from "./routes/storage.routes.js";
import { adminRouter } from "./routes/admin.routes.js";

export const app: Application = express();

// Security Headers
app.disable("x-powered-by");
app.use((_req: Request, res: Response, next: NextFunction) => {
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
        origin.endsWith(".vercel.app")
      ) {
        return cb(null, true);
      }
      return cb(new Error("Origin not allowed by CORS"));
    },
  })
);

app.use(express.json({ limit: "10mb" }));
app.use(express.urlencoded({ extended: true, limit: "10mb" }));

// Health Check
app.get("/api/health", (_req: Request, res: Response) => {
  res.json({
    status: "healthy",
    service: "QuickFix Core API Engine",
    timestamp: new Date().toISOString(),
    version: "1.0.0",
  });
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
  res.status(404).json({ success: false, message: "QuickFix API route not found" });
});

// Global Error Handler (avoid leaking stack traces in production)
app.use((err: Error, _req: Request, res: Response, _next: NextFunction) => {
  const isProd = process.env.NODE_ENV === "production";
  res.status(500).json({
    success: false,
    message: isProd ? "Internal server error" : err.message,
  });
});
