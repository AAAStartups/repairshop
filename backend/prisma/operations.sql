-- Additive migration. Apply once per database with a role that owns Booking.
BEGIN;
SET LOCAL lock_timeout = '5s';
CREATE SCHEMA IF NOT EXISTS fixilex_ops;
REVOKE ALL ON SCHEMA fixilex_ops FROM PUBLIC;
SET LOCAL search_path = fixilex_ops, pg_catalog;

CREATE TABLE IF NOT EXISTS parts (
  sku text PRIMARY KEY, name text NOT NULL, quantity integer NOT NULL DEFAULT 0 CHECK(quantity >= 0),
  minimum integer NOT NULL CHECK(minimum >= 0)
);
CREATE TABLE IF NOT EXISTS movements (
  id uuid PRIMARY KEY, sku text NOT NULL REFERENCES parts, delta integer NOT NULL CHECK(delta <> 0),
  reason text NOT NULL, actor text NOT NULL REFERENCES public."User",
  created timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS movements_by_time ON movements(created DESC);
CREATE TABLE IF NOT EXISTS credits (
  booking text PRIMARY KEY REFERENCES public."Booking", tech text NOT NULL REFERENCES public."Technician",
  paise integer NOT NULL CHECK(paise > 0), actor text NOT NULL REFERENCES public."User",
  created timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS credits_by_tech ON credits(tech,created DESC);
CREATE TABLE IF NOT EXISTS reviews (
  booking text PRIMARY KEY REFERENCES public."Booking", stars smallint NOT NULL CHECK(stars BETWEEN 1 AND 5),
  feedback text NOT NULL, created timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS subscriptions (
  endpoint text PRIMARY KEY, account text NOT NULL REFERENCES public."User" ON DELETE CASCADE,
  portal text NOT NULL, version int NOT NULL, auth text NOT NULL, key text NOT NULL,
  updated timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS subscriptions_by_user ON subscriptions(account);
CREATE TABLE IF NOT EXISTS channels (
  booking text PRIMARY KEY REFERENCES public."Booking" ON DELETE CASCADE,
  topic uuid NOT NULL DEFAULT gen_random_uuid()
);
CREATE TABLE IF NOT EXISTS positions (
  booking text PRIMARY KEY REFERENCES public."Booking" ON DELETE CASCADE,
  tech text NOT NULL REFERENCES public."Technician", latitude double precision NOT NULL,
  longitude double precision NOT NULL, updated timestamptz NOT NULL DEFAULT now()
);
-- Only a generic invalidation signal leaves the private schema. Clients refetch over authenticated HTTP.
CREATE OR REPLACE FUNCTION fixilex_ops.refresh_order() RETURNS trigger LANGUAGE plpgsql
SET search_path = pg_catalog, fixilex_ops AS $$
DECLARE channel_id uuid;
BEGIN
  IF NEW.status IS DISTINCT FROM OLD.status OR NEW."assignedTechId" IS DISTINCT FROM OLD."assignedTechId" THEN
    DELETE FROM positions WHERE booking = NEW.id;
  END IF;
  BEGIN
    SELECT topic INTO channel_id FROM channels WHERE booking = NEW.id;
    IF channel_id IS NOT NULL AND to_regprocedure('realtime.send(jsonb,text,text,boolean)') IS NOT NULL THEN
      PERFORM realtime.send('{}'::jsonb,'refresh',channel_id::text,false);
    END IF;
  EXCEPTION WHEN OTHERS THEN
    RAISE WARNING 'Realtime notification unavailable';
  END;
  RETURN NEW;
END $$;
CREATE OR REPLACE TRIGGER fixilex_order_update AFTER UPDATE ON public."Booking"
FOR EACH ROW EXECUTE FUNCTION fixilex_ops.refresh_order();
COMMIT;
