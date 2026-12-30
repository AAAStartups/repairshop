import { AsyncLocalStorage } from "node:async_hooks";
import { EventEmitter } from "node:events";
import { app } from "./app.js";
import { prisma, runWithWorkerPrisma } from "./db.js";
import { runWithSentryWaitUntil } from "./monitoring/sentry.js";
import { assertAuthConfig } from "./middleware/auth.js";

const requestWaitUntilStorage = new AsyncLocalStorage<(p: Promise<unknown>) => void>();

function createExpressRequest(request: Request, parsedBody: unknown): any {
  const url = new URL(request.url);
  const headers: Record<string, string> = {};
  request.headers.forEach((value, key) => {
    headers[key.toLowerCase()] = value;
  });

  const req: any = new EventEmitter();
  req.method = request.method.toUpperCase();
  req.url = `${url.pathname}${url.search}`;
  req.originalUrl = req.url;
  req.headers = headers;
  req.body = parsedBody;
  // Only trust edge IP headers when TRUST_PROXY_HEADERS=true (set it on the
  // Worker, which always sits behind Cloudflare; never on a directly
  // reachable origin). Otherwise every request shares the placeholder IP
  // and IP rate limits become collective, which fails safe, not open.
  req.ip =
    process.env.TRUST_PROXY_HEADERS === "true"
      ? headers["cf-connecting-ip"] || headers["x-forwarded-for"]?.split(",")[0]?.trim() || "0.0.0.0"
      : "0.0.0.0";
  req.socket = { remoteAddress: req.ip };
  req.connection = req.socket;
  req.httpVersion = "1.1";
  req.httpVersionMajor = 1;
  req.httpVersionMinor = 1;
  req.complete = true;
  req.readable = false;
  req.resume = () => req;
  req.pause = () => req;
  req.destroy = () => req;
  return req;
}

function invokeExpress(request: Request, parsedBody: unknown): Promise<Response> {
  return new Promise((resolve) => {
    const req = createExpressRequest(request, parsedBody);
    const headerMap = new Map<string, string | string[]>();
    const chunks: Uint8Array[] = [];
    let finished = false;

    const res: any = new EventEmitter();
    res.statusCode = 200;
    res.statusMessage = "OK";
    res.headersSent = false;
    res.locals = {};

    res.setHeader = (name: string, value: string | number | readonly string[]) => {
      headerMap.set(name.toLowerCase(), Array.isArray(value) ? value.map(String) : String(value));
      return res;
    };
    res.getHeader = (name: string) => headerMap.get(name.toLowerCase());
    res.hasHeader = (name: string) => headerMap.has(name.toLowerCase());
    res.removeHeader = (name: string) => {
      headerMap.delete(name.toLowerCase());
    };
    res.getHeaders = () => Object.fromEntries(headerMap.entries());
    res.getHeaderNames = () => Array.from(headerMap.keys());
    res.writeHead = (statusCode: number, reasonOrHeaders?: any, maybeHeaders?: any) => {
      res.statusCode = statusCode;
      const hdrs = typeof reasonOrHeaders === "object" ? reasonOrHeaders : maybeHeaders;
      if (hdrs && typeof hdrs === "object") {
        for (const [k, v] of Object.entries(hdrs)) {
          res.setHeader(k, v as string);
        }
      }
      return res;
    };
    res.write = (chunk: Uint8Array | string) => {
      if (chunk !== undefined && chunk !== null && typeof chunk !== "function") {
        chunks.push(typeof chunk === "string" ? new TextEncoder().encode(chunk) : chunk);
      }
      return true;
    };
    res.end = (chunkOrCb?: Uint8Array | string | (() => void), encodingOrCb?: string | (() => void), cb?: () => void) => {
      if (finished) return res;
      finished = true;
      res.headersSent = true;
      if (chunkOrCb !== undefined && chunkOrCb !== null && typeof chunkOrCb !== "function") {
        res.write(chunkOrCb);
      }
      const doneCb = typeof chunkOrCb === "function" ? chunkOrCb : typeof encodingOrCb === "function" ? encodingOrCb : cb;
      res.emit("finish");
      if (doneCb) {
        try { doneCb(); } catch {}
      }

      const totalLen = chunks.reduce((acc, c) => acc + c.length, 0);
      const body = new Uint8Array(totalLen);
      let offset = 0;
      for (const c of chunks) {
        body.set(c, offset);
        offset += c.length;
      }

      const webHeaders = new Headers();
      for (const [k, v] of headerMap.entries()) {
        if (Array.isArray(v)) {
          for (const item of v) webHeaders.append(k, item);
        } else {
          webHeaders.set(k, v);
        }
      }

      const isNullBodyStatus = res.statusCode === 204 || res.statusCode === 205 || res.statusCode === 304;
      resolve(
        new Response(req.method === "HEAD" || isNullBodyStatus ? null : body, {
          status: res.statusCode,
          headers: webHeaders,
        })
      );
      return res;
    };

    try {
      (app as unknown as (req: any, res: any, next: (err?: any) => void) => void)(req, res, (err?: any) => {
        if (!finished) {
          res.statusCode = err ? 500 : 404;
          res.setHeader("content-type", "application/json");
          const verbose =
            process.env.NODE_ENV === "development" || process.env.NODE_ENV === "test";
          res.end(
            JSON.stringify({
              success: false,
              message: err ? (verbose ? String(err.message || err) : "Internal server error") : "Not found",
            })
          );
        }
      });
    } catch (err: any) {
      if (!finished) {
        res.statusCode = 500;
        res.setHeader("content-type", "application/json");
        const verbose =
          process.env.NODE_ENV === "development" || process.env.NODE_ENV === "test";
        res.end(
          JSON.stringify({
            success: false,
            message: verbose ? String(err.message || err) : "Internal server error",
          })
        );
      }
    }
  });
}

// Mirrors app.ts: 1 MB everywhere except base64 photo upload (8 MB).
const MAX_BODY_BYTES = 1 * 1024 * 1024;
const MAX_UPLOAD_BODY_BYTES = 8 * 1024 * 1024;

export default {
  // Location reads already enforce a 90-second TTL. Remove abandoned rows
  // even when a browser closes without sending its stop request.
  async scheduled(_event: unknown, env: Record<string, any>) {
    const url = env.HYPERDRIVE?.connectionString || env.DATABASE_URL;
    if (!url) throw new Error("Database unavailable for cleanup");
    await runWithWorkerPrisma(url, async () => {
      await prisma.$executeRaw`DELETE FROM fixilex_ops.positions WHERE updated < now() - interval '90 seconds'`;
      await prisma.$executeRaw`DELETE FROM fixilex_ops.subscriptions s USING "User" u
        WHERE u.id=s.account AND (s.version<>u."tokenVersion" OR NOT u."isVerified")`;
    });
  },
  async fetch(
    request: Request,
    env: Record<string, any>,
    ctx: { waitUntil: (promise: Promise<unknown>) => void }
  ): Promise<Response> {
    // Copy every string var, NODE_ENV included: dropping it silently
    // weakened JWT/CORS/error-masking gates. A deployed Worker with no
    // NODE_ENV var is treated as production (fail closed); local wrangler
    // dev must set NODE_ENV=development explicitly to get dev behaviour.
    for (const [k, v] of Object.entries(env)) {
      if (typeof v === "string") {
        process.env[k] = v;
      }
    }
    if (typeof env.NODE_ENV !== "string" || !env.NODE_ENV.trim()) {
      process.env.NODE_ENV = "production";
    }

    try {
      assertAuthConfig();
    } catch {
      return new Response(
        JSON.stringify({ success: false, message: "Server configuration error" }),
        { status: 503, headers: { "content-type": "application/json" } }
      );
    }

    let parsedBody: unknown = {};
    const method = request.method.toUpperCase();
    if (method !== "GET" && method !== "HEAD" && method !== "OPTIONS") {
      const pathname = new URL(request.url).pathname;
      const maxBodyBytes =
        pathname === "/api/storage/upload" ? MAX_UPLOAD_BODY_BYTES : MAX_BODY_BYTES;
      const contentLength = Number(request.headers.get("content-length") || "0");
      if (Number.isFinite(contentLength) && contentLength > maxBodyBytes) {
        return new Response(JSON.stringify({ success: false, message: "Payload too large" }), {
          status: 413,
          headers: { "content-type": "application/json" },
        });
      }

      const ct = (request.headers.get("content-type") || "").toLowerCase();
      try {
        const rawText = await request.text();
        if (Buffer.byteLength(rawText, "utf8") > maxBodyBytes) {
          return new Response(JSON.stringify({ success: false, message: "Payload too large" }), {
            status: 413,
            headers: { "content-type": "application/json" },
          });
        }
        if (!rawText.trim()) {
          parsedBody = {};
        } else if (ct.includes("application/json") || ct.includes("+json")) {
          parsedBody = JSON.parse(rawText);
        } else if (ct.includes("application/x-www-form-urlencoded")) {
          parsedBody = Object.fromEntries(new URLSearchParams(rawText).entries());
        } else {
          parsedBody = {};
        }
      } catch {
        return new Response(JSON.stringify({ success: false, message: "Invalid request body" }), {
          status: 400,
          headers: { "content-type": "application/json" },
        });
      }
    }

    const dbUrl = env.HYPERDRIVE?.connectionString || env.DATABASE_URL || process.env.DATABASE_URL;
    if (!dbUrl) {
      return new Response(JSON.stringify({ success: false, message: "Server configuration error" }), {
        status: 503,
        headers: { "content-type": "application/json" },
      });
    }

    const waitUntilFn = (p: Promise<unknown>) => ctx.waitUntil(p);
    return requestWaitUntilStorage.run(waitUntilFn, () =>
      runWithSentryWaitUntil(waitUntilFn, () =>
        runWithWorkerPrisma(dbUrl, () => invokeExpress(request, parsedBody), waitUntilFn)
      )
    );
  },
};
