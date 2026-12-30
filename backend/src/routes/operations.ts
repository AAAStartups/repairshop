import { Router, Response } from "express";
import { z } from "zod";
import { prisma } from "../db.js";
import {
  authenticate,
  AuthenticatedRequest,
  requireRole,
} from "../middleware/auth.js";
import { buildPushHTTPRequest } from "@pushforge/builder";

export const operations = Router();
operations.use(authenticate);
operations.use((_req, res, next) => {
  res.setHeader("Cache-Control", "private, no-store");
  next();
});
const admin = requireRole("ADMIN");
const tech = requireRole("TECHNICIAN");
const customer = requireRole("CUSTOMER");
class Conflict extends Error {}
type Request = AuthenticatedRequest;
const run =
  (fn: (req: Request) => Promise<unknown>) =>
  async (req: Request, res: Response) => {
    try {
      res.json({ success: true, data: await fn(req) });
    } catch (e) {
      if (e instanceof z.ZodError)
        return res
          .status(400)
          .json({ success: false, message: "Check the submitted fields." });
      if (e instanceof Conflict)
        return res.status(409).json({ success: false, message: e.message });
      console.error("Operations request failed", req.route.path);
      res
        .status(500)
        .json({
          success: false,
          message: "Unable to complete request. Refresh before retrying.",
        });
    }
  };

operations.get(
  "/overview",
  admin,
  run(async () => {
    const [parts, movements, reviews, earnings, receipts] = await Promise.all([
      prisma.$queryRaw`SELECT * FROM fixilex_ops.parts ORDER BY quantity <= minimum DESC, sku`,
      prisma.$queryRaw`SELECT sku,delta,reason,created FROM fixilex_ops.movements ORDER BY created DESC LIMIT 50`,
      prisma.$queryRaw`SELECT b."bookingNumber",r.stars,r.feedback,r.created FROM fixilex_ops.reviews r
      JOIN "Booking" b ON b.id=r.booking ORDER BY r.created DESC LIMIT 100`,
      prisma.$queryRaw`SELECT b."bookingNumber",t."fullName",c.paise,c.created FROM fixilex_ops.credits c
      JOIN "Booking" b ON b.id=c.booking JOIN "Technician" t ON t.id=c.tech ORDER BY c.created DESC LIMIT 100`,
      prisma.$queryRaw`SELECT to_char(("completedAt" AT TIME ZONE 'UTC') AT TIME ZONE 'Asia/Kolkata','YYYY-MM') AS month,
      count(*)::int AS jobs, sum("totalAmount")::float8 AS revenue FROM "Booking"
      WHERE status='PAYMENT_COMPLETED' AND "paymentStatus"='PAID' AND "completedAt" IS NOT NULL
      GROUP BY 1 ORDER BY 1 DESC LIMIT 12`,
    ]);
    return { parts, movements, reviews, earnings, receipts };
  }),
);

const sku = z
  .string()
  .trim()
  .toUpperCase()
  .regex(/^[A-Z0-9._-]{1,50}$/);
operations.post(
  "/parts",
  admin,
  run(async (req) => {
    const p = z
      .object({
        sku,
        name: z.string().trim().min(1).max(100),
        minimum: z.number().int().min(0).max(1000000),
      })
      .parse(req.body);
    const n =
      await prisma.$executeRaw`INSERT INTO fixilex_ops.parts(sku,name,minimum)
    VALUES(${p.sku},${p.name},${p.minimum}) ON CONFLICT DO NOTHING`;
    if (!n) throw new Conflict("SKU already exists.");
    return true;
  }),
);
operations.post(
  "/movements",
  admin,
  run(async (req) => {
    const m = z
      .object({
        id: z.string().uuid(),
        sku,
        delta: z
          .number()
          .int()
          .min(-1000000)
          .max(1000000)
          .refine((n) => n !== 0),
        reason: z.string().trim().min(1).max(160),
      })
      .parse(req.body);
    return prisma.$transaction(async (tx) => {
      const rows = await tx.$queryRaw<
        { quantity: number }[]
      >`SELECT quantity FROM fixilex_ops.parts WHERE sku=${m.sku} FOR UPDATE`;
      if (!rows.length) throw new Conflict("Unknown SKU.");
      const inserted =
        await tx.$executeRaw`INSERT INTO fixilex_ops.movements(id,sku,delta,reason,actor)
      VALUES(${m.id}::uuid,${m.sku},${m.delta},${m.reason},${req.user!.userId}) ON CONFLICT DO NOTHING`;
      if (!inserted) throw new Conflict("Already recorded. Refresh stock.");
      if (rows[0].quantity + m.delta < 0)
        throw new Conflict("Not enough stock.");
      await tx.$executeRaw`UPDATE fixilex_ops.parts SET quantity=quantity+${m.delta} WHERE sku=${m.sku}`;
      return true;
    });
  }),
);
operations.post(
  "/earnings",
  admin,
  run(async (req) => {
    const { number, paise } = z
      .object({
        number: z.string().trim().min(1).max(80).toUpperCase(),
        paise: z.number().int().positive().max(100000000),
      })
      .parse(req.body);
    const n =
      await prisma.$executeRaw`INSERT INTO fixilex_ops.credits(booking,tech,paise,actor)
    SELECT id,"assignedTechId",${paise},${req.user!.userId} FROM "Booking"
    WHERE "bookingNumber"=${number} AND "assignedTechId" IS NOT NULL AND status='PAYMENT_COMPLETED'
    AND "paymentStatus"='PAID' AND round("totalAmount"::numeric*100)>=${paise} ON CONFLICT DO NOTHING`;
    if (!n)
      throw new Conflict(
        "Check the paid order, assigned technician and amount. Only one credit per job.",
      );
    return true;
  }),
);
operations.get(
  "/earnings",
  tech,
  run(async (req) => {
    const phone = req.user!.phoneNumber;
    return prisma.$queryRaw`SELECT b."bookingNumber",c.paise,c.created,
    (sum(c.paise) OVER ())::float8 AS total,
    (sum(c.paise) FILTER (WHERE c.created >= date_trunc('month',now() AT TIME ZONE 'Asia/Kolkata') AT TIME ZONE 'Asia/Kolkata') OVER ())::float8 AS month
    FROM fixilex_ops.credits c JOIN "Booking" b ON b.id=c.booking JOIN "Technician" t ON t.id=c.tech
    WHERE t."phoneNumber"=${phone} AND b."paymentStatus"='PAID' ORDER BY c.created DESC LIMIT 100`;
  }),
);

operations.post(
  "/reviews",
  customer,
  run(async (req) => {
    const { number, stars, feedback } = z
      .object({
        number: z.string().min(1).max(80),
        stars: z.number().int().min(1).max(5),
        feedback: z.string().trim().max(800),
      })
      .parse(req.body);
    const n =
      await prisma.$executeRaw`INSERT INTO fixilex_ops.reviews(booking,stars,feedback)
    SELECT id,${stars},${feedback} FROM "Booking" WHERE "bookingNumber"=${number} AND "userId"=${req.user!.userId}
      AND status='PAYMENT_COMPLETED' AND "paymentStatus"='PAID' ON CONFLICT DO NOTHING`;
    if (!n)
      throw new Conflict("This repair is not eligible or already reviewed.");
    return true;
  }),
);

operations.post(
  "/location",
  tech,
  run(async (req) => {
    const { number, latitude, longitude, stop } = z
      .object({
        number: z.string().min(1).max(80),
        stop: z.boolean().default(false),
        latitude: z.number().min(-90).max(90).optional(),
        longitude: z.number().min(-180).max(180).optional(),
      })
      .parse(req.body);
    const phone = req.user!.phoneNumber;
    if (stop) {
      await prisma.$executeRaw`DELETE FROM fixilex_ops.positions p USING "Booking" b,"Technician" t
      WHERE p.booking=b.id AND b."bookingNumber"=${number} AND p.tech=t.id AND t."phoneNumber"=${phone}`;
      return true;
    }
    if (latitude === undefined || longitude === undefined)
      throw new Conflict("Coordinates required.");
    const n =
      await prisma.$executeRaw`INSERT INTO fixilex_ops.positions(booking,tech,latitude,longitude)
    SELECT b.id,t.id,${latitude},${longitude} FROM "Booking" b JOIN "Technician" t ON b."assignedTechId"=t.id
    WHERE b."bookingNumber"=${number} AND t."phoneNumber"=${phone} AND t."isActive"
    AND b.status IN ('EN_ROUTE_TO_PICKUP','DISPATCHED_FOR_RETURN')
    ON CONFLICT(booking) DO UPDATE SET latitude=excluded.latitude,longitude=excluded.longitude,tech=excluded.tech,updated=now()`;
    if (!n)
      throw new Conflict(
        "Only the assigned technician can share during a trip.",
      );
    return true;
  }),
);

export async function liveDetails(id: string, status: string) {
  if (["CANCELLED", "PAYMENT_COMPLETED"].includes(status)) return {};
  const [row] = await prisma.$queryRaw<{ topic: string }[]>`WITH added AS (
    INSERT INTO fixilex_ops.channels(booking) VALUES(${id}) ON CONFLICT DO NOTHING RETURNING topic
  ) SELECT topic::text FROM added UNION ALL SELECT topic::text FROM fixilex_ops.channels WHERE booking=${id} LIMIT 1`;
  const url = process.env.SUPABASE_URL;
  const candidate = process.env.SUPABASE_ANON_KEY || "";
  const key =
    candidate.startsWith("sb_publishable_") ||
    (candidate.startsWith("ey") &&
      JSON.parse(Buffer.from(candidate.split(".")[1], "base64url").toString())
        .role === "anon")
      ? candidate
      : null;
  let position;
  if (["EN_ROUTE_TO_PICKUP", "DISPATCHED_FOR_RETURN"].includes(status)) {
    [position] = await prisma.$queryRaw<
      any[]
    >`SELECT latitude,longitude,updated FROM fixilex_ops.positions p JOIN "Booking" b ON b.id=p.booking
      WHERE b.id=${id} AND b."assignedTechId"=p.tech AND b.status=${status} AND p.updated>now()-interval '90 seconds'`;
  }
  return {
    position,
    live: row && url && key ? { url, key, topic: row.topic } : undefined,
  };
}

function vapid() {
  const privateJWK = JSON.parse(process.env.WEB_PUSH_JWK || "{}");
  if (!privateJWK.d) throw new Conflict("Notifications unavailable.");
  return privateJWK;
}
operations.post(
  "/push-status",
  run(async (req) => {
    const endpoint = pushEndpoint.parse(req.body.endpoint);
    const u = req.user!;
    const [row] = await prisma.$queryRaw<
      { enabled: boolean }[]
    >`SELECT EXISTS(SELECT 1 FROM fixilex_ops.subscriptions WHERE
    account=${u.userId} AND portal=${u.role} AND version=${u.tokenVersion} AND endpoint=${endpoint}) AS enabled`;
    return row.enabled;
  }),
);
operations.get(
  "/push-key",
  run(async () => {
    const k = vapid();
    return Buffer.concat([
      Buffer.from([4]),
      Buffer.from(k.x, "base64url"),
      Buffer.from(k.y, "base64url"),
    ]).toString("base64url");
  }),
);
const pushEndpoint = z
  .string()
  .max(2048)
  .url()
  .refine((value) => {
    if (!URL.canParse(value)) return false;
    const u = new URL(value);
    return (
      u.protocol === "https:" &&
      !u.port &&
      !u.username &&
      !u.password &&
      /^(fcm\.googleapis\.com|updates\.push\.services\.mozilla\.com|([a-z0-9-]+\.)?web\.push\.apple\.com|[a-z0-9-]+\.notify\.windows\.com)$/.test(
        u.hostname,
      )
    );
  });
operations.post(
  "/push",
  run(async (req) => {
    const { endpoint, keys } = z
      .object({
        endpoint: pushEndpoint,
        keys: z.object({
          p256dh: z.string().regex(/^[\w-]{87}$/),
          auth: z.string().regex(/^[\w-]{22}$/),
        }),
      })
      .parse(req.body);
    const u = req.user!;
    await prisma.$executeRaw`INSERT INTO fixilex_ops.subscriptions(endpoint,account,portal,version,auth,key)
    VALUES(${endpoint},${u.userId},${u.role},${u.tokenVersion},${keys.auth},${keys.p256dh})
    ON CONFLICT(endpoint) DO UPDATE SET account=excluded.account,portal=excluded.portal,
    version=excluded.version,auth=excluded.auth,key=excluded.key,updated=now()`;
    return true;
  }),
);
operations.post(
  "/unsubscribe",
  run(async (req) => {
    const endpoint = pushEndpoint.parse(req.body.endpoint);
    await prisma.$executeRaw`DELETE FROM fixilex_ops.subscriptions WHERE endpoint=${endpoint} AND account=${req.user!.userId}`;
    return true;
  }),
);

export async function notifyOrder(
  id: string,
  target: "customer" | "staff" | "both",
) {
  if (!process.env.WEB_PUSH_JWK) return;
  try {
    const rows = await prisma.$queryRaw<
      { endpoint: string; key: string; auth: string }[]
    >`
      SELECT s.endpoint,s.key,s.auth FROM fixilex_ops.subscriptions s JOIN "User" u ON u.id=s.account
      JOIN "Booking" b ON b.id=${id} LEFT JOIN "Technician" t ON t.id=b."assignedTechId"
      WHERE s.version=u."tokenVersion" AND u."isVerified" AND (
        (${target}<>'staff' AND s.portal='CUSTOMER' AND u.id=b."userId") OR
        (${target}<>'customer' AND ((s.portal='ADMIN' AND u.role='ADMIN') OR
          (s.portal='TECHNICIAN' AND u.role IN ('ADMIN','TECHNICIAN') AND t."phoneNumber"=u."phoneNumber"))))
      ORDER BY s.updated DESC LIMIT 20`;
    const results = await Promise.allSettled(
      rows.map(async (s) => {
        const { endpoint, headers, body } = await buildPushHTTPRequest({
          privateJWK: vapid(),
          subscription: {
            endpoint: pushEndpoint.parse(s.endpoint),
            keys: { auth: s.auth, p256dh: s.key },
          },
          message: {
            adminContact: "https://kaptonlab.pages.dev/",
            payload: {
              title: "Fixilex",
              body: "A repair order has changed. Open Fixilex for details.",
            },
          },
        });
        const response = await fetch(endpoint, {
          method: "POST",
          headers,
          body: Buffer.from(body),
          redirect: "error",
          signal: AbortSignal.timeout(3500),
        });
        if ([404, 410].includes(response.status))
          await prisma.$executeRaw`DELETE FROM fixilex_ops.subscriptions WHERE endpoint=${endpoint}`;
        else if (!response.ok) console.warn("Push rejected", response.status);
      }),
    );
    if (results.some((r) => r.status === "rejected"))
      console.warn("Push delivery incomplete");
  } catch {
    console.error("Order notification unavailable");
  }
}
