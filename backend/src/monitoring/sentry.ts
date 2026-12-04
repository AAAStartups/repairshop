import { AsyncLocalStorage } from "node:async_hooks";
import crypto from "node:crypto";

const sentryWaitUntilStorage = new AsyncLocalStorage<(p: Promise<unknown>) => void>();

export function runWithSentryWaitUntil<T>(
  waitUntil: (p: Promise<unknown>) => void,
  fn: () => Promise<T>
): Promise<T> {
  return sentryWaitUntilStorage.run(waitUntil, fn);
}

interface SentryDsnParts {
  endpoint: string;
  publicKey: string;
}

function parseSentryDsn(dsn: string): SentryDsnParts | null {
  try {
    const parsed = new URL(dsn.trim());
    const publicKey = parsed.username;
    const projectId = parsed.pathname.replace(/^\/+/, "");
    if (!publicKey || !projectId) return null;
    const endpoint = `${parsed.protocol}//${parsed.host}/api/${projectId}/envelope/`;
    return { endpoint, publicKey };
  } catch {
    return null;
  }
}

async function sendToSentry(
  err: Error,
  context: { requestId?: string; method?: string; path?: string }
): Promise<void> {
  const dsn = process.env.SENTRY_DSN;
  if (!dsn) return;
  const parts = parseSentryDsn(dsn);
  if (!parts) return;

  try {
    const eventId = crypto.randomBytes(16).toString("hex");
    const header = JSON.stringify({ event_id: eventId, sent_at: new Date().toISOString() });
    const itemHeader = JSON.stringify({ type: "event" });
    const event = JSON.stringify({
      event_id: eventId,
      timestamp: Date.now() / 1000,
      platform: "node",
      environment: process.env.VERCEL_ENV || process.env.NODE_ENV || "production",
      level: "error",
      logger: "express",
      tags: {
        requestId: context.requestId || "unknown",
        method: context.method || "unknown",
        path: context.path || "unknown",
      },
      exception: {
        values: [
          {
            type: err.name || "Error",
            value: err.message,
          },
        ],
      },
    });

    await fetch(parts.endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-sentry-envelope",
        "X-Sentry-Auth": `Sentry sentry_version=7, sentry_key=${parts.publicKey}, sentry_client=kaptonlab-backend/1.0.0`,
      },
      body: `${header}\n${itemHeader}\n${event}`,
    });
  } catch {
    // Never throw from error reporter
  }
}

/**
 * Reports an unhandled backend error as structured JSON to stdout/stderr
 * and forwards it to Sentry's Envelope API (via waitUntil in Workers) if SENTRY_DSN is set.
 */
export function reportBackendError(
  err: Error,
  context: { requestId?: string; method?: string; path?: string }
): void {
  const payload = {
    level: "error",
    service: "kaptonlab-backend",
    timestamp: new Date().toISOString(),
    requestId: context.requestId,
    method: context.method,
    path: context.path,
    error: err.name || "Error",
    message: err.message,
  };
  console.error(JSON.stringify(payload));

  const task = sendToSentry(err, context);
  const waitUntil = sentryWaitUntilStorage.getStore();
  if (waitUntil) {
    waitUntil(task);
  }
}
