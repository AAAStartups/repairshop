import { AsyncLocalStorage } from "node:async_hooks";
import { PrismaClient } from "@prisma/client";
import { PrismaPg } from "@prisma/adapter-pg";
import pg from "pg";

const globalForPrisma = globalThis as unknown as {
  prisma: PrismaClient | undefined;
};

const workerPrismaStorage = new AsyncLocalStorage<PrismaClient>();

function getDefaultPrisma(): PrismaClient {
  if (!globalForPrisma.prisma) {
    globalForPrisma.prisma = new PrismaClient({
      log: process.env.NODE_ENV === "development" ? ["error", "warn"] : ["error"],
    });
  }
  return globalForPrisma.prisma;
}

/**
 * Runs a Cloudflare Worker request with a request-scoped PrismaPg client
 * backed by pg.Pool (over cloudflare:sockets) and cleans up the pool afterward.
 */
export async function runWithWorkerPrisma<T>(
  connectionString: string,
  fn: () => Promise<T>,
  waitUntil?: (p: Promise<unknown>) => void
): Promise<T> {
  const pool = new pg.Pool({
    connectionString,
    max: 1,
    connectionTimeoutMillis: 8000,
    idleTimeoutMillis: 1000,
  });
  const adapter = new PrismaPg(pool);
  const client = new PrismaClient({ adapter });

  try {
    return await workerPrismaStorage.run(client, fn);
  } finally {
    const cleanup = Promise.allSettled([client.$disconnect(), pool.end()]);
    if (waitUntil) {
      waitUntil(cleanup);
    } else {
      await cleanup;
    }
  }
}

export const prisma: PrismaClient = new Proxy({} as PrismaClient, {
  get(_target, prop, receiver) {
    const client = workerPrismaStorage.getStore() ?? getDefaultPrisma();
    const value = Reflect.get(client, prop, client);
    return typeof value === "function" ? value.bind(client) : value;
  },
});
