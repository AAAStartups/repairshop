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
    tokenVersion?: number;
  };
}

export async function authenticate(
  req: AuthenticatedRequest,
  res: Response,
  next: NextFunction
) {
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
      tokenVersion?: number;
    };
    if (!decoded?.userId) {
      return res.status(401).json({ success: false, message: "Invalid token payload" });
    }

    const dbUser = await prisma.user.findUnique({
      where: { id: decoded.userId },
      select: { role: true, isVerified: true, tokenVersion: true },
    });

    if (!dbUser || !dbUser.isVerified) {
      return res.status(401).json({ success: false, message: "Account is inactive or unverified" });
    }
    if (decoded.tokenVersion !== undefined && decoded.tokenVersion !== dbUser.tokenVersion) {
      return res.status(401).json({ success: false, message: "Session has been logged out or revoked" });
    }

    req.user = {
      userId: decoded.userId,
      phoneNumber: decoded.phoneNumber,
      role: dbUser.role,
      tokenVersion: dbUser.tokenVersion,
    };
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
    if (!allowedRoles.includes(req.user.role)) {
      return res.status(403).json({
        success: false,
        message: `Access denied. Required role: ${allowedRoles.join(" or ")}`,
      });
    }
    next();
  };
}

export async function optionalAuthenticate(
  req: AuthenticatedRequest,
  _res: Response,
  next: NextFunction
) {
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
      tokenVersion?: number;
    };
    if (decoded?.userId) {
      const dbUser = await prisma.user.findUnique({
        where: { id: decoded.userId },
        select: { role: true, isVerified: true, tokenVersion: true },
      });
      if (
        dbUser &&
        dbUser.isVerified &&
        (decoded.tokenVersion === undefined || decoded.tokenVersion === dbUser.tokenVersion)
      ) {
        req.user = {
          userId: decoded.userId,
          phoneNumber: decoded.phoneNumber,
          role: dbUser.role,
          tokenVersion: dbUser.tokenVersion,
        };
      }
    }
  } catch {
    // optional token failure can continue as guest
  }
  next();
}
