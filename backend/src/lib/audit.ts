import { prisma } from "../db.js";

export interface AuditEntry {
  actorId?: string | null;
  actorRole?: string | null;
  action: string;
  entity: string;
  entityId?: string | null;
  // Non-sensitive context only: never pass phone numbers, secrets, tokens,
  // addresses, or raw request bodies here.
  metadata?: Record<string, unknown> | null;
}

/**
 * Append-only audit trail for privileged mutations (admin, claim, advance,
 * payment, catalog writes). Never throws into the request path: a failed
 * audit write is logged server-side and the request result stands, so an
 * AuditLog outage cannot take down dispatch. Callers should still treat a
 * missing audit row as an operational alert, not as success proof.
 */
export async function writeAuditLog(entry: AuditEntry): Promise<void> {
  try {
    await prisma.auditLog.create({
      data: {
        actorId: entry.actorId ?? null,
        actorRole: entry.actorRole ?? null,
        action: entry.action.slice(0, 80),
        entity: entry.entity.slice(0, 80),
        entityId: entry.entityId ?? null,
        metadata: (entry.metadata ?? undefined) as never,
      },
    });
  } catch (error) {
    console.error("[audit] failed to write audit log", {
      action: entry.action,
      entity: entry.entity,
      entityId: entry.entityId ?? null,
      error: error instanceof Error ? error.message : "unknown",
    });
  }
}
