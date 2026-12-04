import { EventEmitter } from "node:events";
import { app } from "./app.js";
import { runWithWorkerPrisma } from "./db.js";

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
  req.ip = headers["cf-connecting-ip"] || headers["x-forwarded-for"]?.split(",")[0]?.trim() || "0.0.0.0";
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
      if (chunk !== undefined && chunk !== null) {
        chunks.push(typeof chunk === "string" ? new TextEncoder().encode(chunk) : chunk);
      }
      return true;
    };
    res.end = (chunk?: Uint8Array | string) => {
      if (finished) return res;
      finished = true;
      res.headersSent = true;
      if (chunk !== undefined && chunk !== null) {
        res.write(chunk);
      }
      res.emit("finish");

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

      resolve(
        new Response(req.method === "HEAD" ? null : body, {
          status: res.statusCode,
          headers: webHeaders,
        })
      );
      return res;
    };

    (app as unknown as (req: any, res: any, next: (err?: any) => void) => void)(req, res, (err?: any) => {
      if (!finished) {
        res.statusCode = err ? 500 : 404;
        res.setHeader("content-type", "application/json");
        res.end(JSON.stringify({ success: false, message: err?.message || "Not found" }));
      }
    });
  });
}

export default {
  async fetch(
    request: Request,
    env: Record<string, any>,
    ctx: { waitUntil: (promise: Promise<unknown>) => void }
  ): Promise<Response> {
    for (const [k, v] of Object.entries(env)) {
      if (typeof v === "string" && k !== "NODE_ENV") {
        process.env[k] = v;
      }
    }

    let parsedBody: unknown = undefined;
    const method = request.method.toUpperCase();
    if (method !== "GET" && method !== "HEAD") {
      const ct = (request.headers.get("content-type") || "").toLowerCase();
      try {
        const rawText = await request.text();
        if (ct.includes("application/json") || ct.includes("+json")) {
          parsedBody = rawText.trim() ? JSON.parse(rawText) : {};
        } else if (ct.includes("application/x-www-form-urlencoded")) {
          parsedBody = Object.fromEntries(new URLSearchParams(rawText).entries());
        } else {
          parsedBody = rawText;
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
      return new Response(JSON.stringify({ success: false, message: "DATABASE_URL secret is not configured" }), {
        status: 500,
        headers: { "content-type": "application/json" },
      });
    }

    return runWithWorkerPrisma(
      dbUrl,
      () => invokeExpress(request, parsedBody),
      (p) => ctx.waitUntil(p)
    );
  },
};
