import { Request, Response, NextFunction } from "express";
import jwt from "jsonwebtoken";
import { prisma } from "../db.js";

/**
 * Fail closed in every environment: there is no hardcoded fallback secret.
 * Local development must set JWT_SECRET (>= 32 random characters) in the
 * backend .env / Worker secrets, exactly like production.
 */
export function getJwtSecret(): string {
  const secret = process.env.JWT_SECRET?.trim();
  if (!secret || secret.length < 32) {
    throw new Error(
      "JWT_SECRET must be configured with at least 32 characters (set it in backend .env for local dev, or as a Worker secret in production)"
    );
  }
  return secret;
}

/** Startup assertion for server/worker entry points. Throws if misconfigured. */
export function assertAuthConfig(): void {
  getJwtSecret();
}

const ROLE_RANK: Record<string, number> = { CUSTOMER: 0, TECHNICIAN: 1, ADMIN: 2 };

/**
 * The token's portal claim is a ceiling on the effective role, never a floor:
 * a TECHNICIAN-portal token caps an ADMIN account at TECHNICIAN, a
 * CUSTOMER-portal token caps everyone at CUSTOMER, and a missing/unknown
 * portal caps at CUSTOMER. The DB role can only lower it further.
 */
export function effectiveRoleForPortal(dbRole: string, portal?: string): string {
  const dbRank = ROLE_RANK[dbRole] ?? 0;
  const portalRank = portal !== undefined && portal in ROLE_RANK ? ROLE_RANK[portal] : 0;
  const rank = Math.min(dbRank, portalRank);
  return rank >= 2 ? "ADMIN" : rank === 1 ? "TECHNICIAN" : "CUSTOMER";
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
  } catch {
    // Never leak configuration details to clients.
    return res.status(503).json({ success: false, message: "Authentication service temporarily unavailable" });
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

    const effectiveRole = effectiveRoleForPortal(dbUser.role, decoded.portal);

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
          role: effectiveRoleForPortal(dbUser.role, decoded.portal),
          tokenVersion: dbUser.tokenVersion,
        };
      }
    }
  } catch {
    // Unauthenticated optional requests continue safely
  }
  return next();
}
