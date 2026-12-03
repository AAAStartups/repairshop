import { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { prisma } from "../db.js";

export function getJwtSecret(): string {
  const secret = process.env.JWT_SECRET?.trim();
  if (secret) return secret;
  if (process.env.NODE_ENV === "production") {
    throw new Error("JWT_SECRET environment variable must be configured in production");
  }
  return "quickfix_super_secure_jwt_secret_dev_2026_key";
}

export interface AuthenticatedRequest extends Request {
  user?: {
    userId: string;
    phoneNumber: string;
    role: string;
  };
}

export function authenticate(req: AuthenticatedRequest, res: Response, next: NextFunction) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return res.status(401).json({ success: false, message: "Missing or invalid authorization token" });
  }

  const token = authHeader.split(" ")[1];
  try {
    const decoded = jwt.verify(token, getJwtSecret(), {
      algorithms: ["HS256"],
    }) as {
      userId: string;
      phoneNumber: string;
      role: string;
    };
    if (!decoded?.userId) {
      return res.status(401).json({ success: false, message: "Invalid token payload" });
    }
    req.user = decoded;
    next();
  } catch {
    return res.status(401).json({ success: false, message: "Token expired or invalid" });
  }
}

export function requireRole(...allowedRoles: string[]) {
  return async (req: AuthenticatedRequest, res: Response, next: NextFunction) => {
    if (!req.user?.userId) {
      return res.status(401).json({ success: false, message: "Authentication required" });
    }
    try {
      const dbUser = await prisma.user.findUnique({
        where: { id: req.user.userId },
        select: { role: true, isVerified: true },
      });
      if (!dbUser || !dbUser.isVerified) {
        return res.status(403).json({ success: false, message: "Account is not verified or no longer active" });
      }
      if (!allowedRoles.includes(dbUser.role)) {
        return res.status(403).json({
          success: false,
          message: `Access denied. Required role: ${allowedRoles.join(" or ")}`,
        });
      }
      req.user.role = dbUser.role;
      next();
    } catch {
      return res.status(500).json({ success: false, message: "Failed to verify authorization role" });
    }
  };
}

export function optionalAuthenticate(req: AuthenticatedRequest, res: Response, next: NextFunction) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return next();
  }

  const token = authHeader.split(" ")[1];
  try {
    const decoded = jwt.verify(token, getJwtSecret(), {
      algorithms: ["HS256"],
    }) as {
      userId: string;
      phoneNumber: string;
      role: string;
    };
    if (decoded?.userId) {
      req.user = decoded;
    }
  } catch {
    // optional token failure can continue as guest
  }
  next();
}
