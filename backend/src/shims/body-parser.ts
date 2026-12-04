import type { NextFunction, Request, Response } from "express";

function readBody(req: Request, limitBytes: number): Promise<string> {
  if (req.method === "GET" || req.method === "HEAD" || req.method === "OPTIONS" || req.complete) {
    return Promise.resolve("");
  }
  return new Promise((resolve, reject) => {
    const chunks: Buffer[] = [];
    let total = 0;
    req.on("data", (chunk: Buffer | string) => {
      const buf = typeof chunk === "string" ? Buffer.from(chunk) : chunk;
      total += buf.length;
      if (total > limitBytes) {
        reject(new Error("Payload too large"));
        return;
      }
      chunks.push(buf);
    });
    req.on("end", () => resolve(Buffer.concat(chunks).toString("utf8")));
    req.on("error", reject);
  });
}

function parseLimit(limit?: string | number): number {
  if (typeof limit === "number") return limit;
  if (!limit) return 10 * 1024 * 1024;
  const m = String(limit).toLowerCase().match(/^(\d+)(kb|mb)?$/);
  if (!m) return 10 * 1024 * 1024;
  const n = Number(m[1]);
  if (m[2] === "kb") return n * 1024;
  if (m[2] === "mb") return n * 1024 * 1024;
  return n;
}

export function json(opts?: { limit?: string | number }) {
  const maxBytes = parseLimit(opts?.limit);
  return async (req: Request, _res: Response, next: NextFunction) => {
    if (req.body !== undefined || req.method === "GET" || req.method === "HEAD") {
      if (req.body === undefined) req.body = {};
      return next();
    }
    const ct = (req.headers["content-type"] || "").toLowerCase();
    if (!ct.includes("application/json") && !ct.includes("+json")) {
      req.body = {};
      return next();
    }
    try {
      const raw = await readBody(req, maxBytes);
      req.body = raw.trim() ? JSON.parse(raw) : {};
      return next();
    } catch (err) {
      return next(err);
    }
  };
}

export function urlencoded(opts?: { limit?: string | number; extended?: boolean }) {
  const maxBytes = parseLimit(opts?.limit);
  return async (req: Request, _res: Response, next: NextFunction) => {
    if (req.body !== undefined || req.method === "GET" || req.method === "HEAD") {
      if (req.body === undefined) req.body = {};
      return next();
    }
    const ct = (req.headers["content-type"] || "").toLowerCase();
    if (!ct.includes("application/x-www-form-urlencoded")) {
      req.body = {};
      return next();
    }
    try {
      const raw = await readBody(req, maxBytes);
      req.body = Object.fromEntries(new URLSearchParams(raw).entries());
      return next();
    } catch (err) {
      return next(err);
    }
  };
}

export function text() {
  return (_req: Request, _res: Response, next: NextFunction) => next();
}

export function raw() {
  return (_req: Request, _res: Response, next: NextFunction) => next();
}

export default { json, urlencoded, text, raw };
