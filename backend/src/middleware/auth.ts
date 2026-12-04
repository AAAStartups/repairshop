import { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { prisma } from "../db.js";

export function getJwtSecret(): string {
  const secret = process.env.JWT_SECRET?.trim();
  if (secret) return secret;
  if (process.env.NODE_ENV === "production") {
    throw new Error("JWT_SECRET environment variable must be configured in production");
  }
  return "kaptonlab_dev_only_jwt_secret_key";
}

export interface AuthenticatedRequest extends Request {
  user?: {
    userId: string;
    phoneNumber: string;
    role: string;
    tokenVersion?: number;
  };
}

interface TokenPayload {
  userId: string;
  phoneNumber: string;
  role: string;
  portal?: string;
  tokenVersion?: number;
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

  let secret: string;
  try {
    secret = getJwtSecret();
  } catch (err: any) {
    return res.status(500).json({ success: false, message: err.message });
  }

  const token = authHeader.split(" ")[1];
  let decoded: TokenPayload;
  try {
    decoded = jwt.verify(token, secret, { algorithms: ["HS256"] }) as TokenPayload;
  } catch {
    return res.status(401).json({ success: false, message: "Token expired or invalid" });
  }

  if (!decoded?.userId) {
    return res.status(401).json({ success: false, message: "Invalid token payload" });
  }

  try {
    const dbUser = await prisma.user.findUnique({
      where: { id: decoded.userId },
      select: { phoneNumber: true, role: true, isVerified: true, tokenVersion: true },
    });

    if (!dbUser || !dbUser.isVerified) {
      return res.status(401).json({ success: false, message: "Account is inactive or unverified" });
    }
    if (decoded.tokenVersion !== dbUser.tokenVersion) {
      return res.status(401).json({ success: false, message: "Session has been logged out or revoked" });
    }

    // Customer-portal tokens stay scoped to CUSTOMER even if the user also holds a staff role
    const effectiveRole = decoded.portal === "CUSTOMER" ? "CUSTOMER" : dbUser.role;

    req.user = {
      userId: decoded.userId,
      phoneNumber: dbUser.phoneNumber,
      role: effectiveRole,
      tokenVersion: dbUser.tokenVersion,
    };
    return next();
  } catch {
    return res.status(503).json({ success: false, message: "Authentication service temporarily unavailable" });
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
    return next();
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
    const decoded = jwt.verify(token, getJwtSecret(), { algorithms: ["HS256"] }) as TokenPayload;
    if (decoded?.userId) {
      const dbUser = await prisma.user.findUnique({
        where: { id: decoded.userId },
        select: { phoneNumber: true, role: true, isVerified: true, tokenVersion: true },
      });
      if (dbUser && dbUser.isVerified && decoded.tokenVersion === dbUser.tokenVersion) {
        req.user = {
          userId: decoded.userId,
          phoneNumber: dbUser.phoneNumber,
          role: decoded.portal === "CUSTOMER" ? "CUSTOMER" : dbUser.role,
          tokenVersion: dbUser.tokenVersion,
        };
      }
    }
  } catch {
    // Unauthenticated optional requests continue safely
  }
  return next();
}
