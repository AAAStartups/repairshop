-- Enable Row-Level Security (RLS) on all public tables in Supabase PostgreSQL.
-- Prisma connects as the table owner / service connection (bypassing RLS),
-- while Supabase's public anon/authenticated PostgREST roles are denied by default
-- because no permissive policies are granted on these tables.

ALTER TABLE public."User" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Address" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Brand" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."DeviceModel" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."RepairService" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Technician" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Booking" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."BookingRepairItem" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."OrderTimelineEvent" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."OtpChallenge" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."RateLimitBucket" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Upload" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."AuditLog" ENABLE ROW LEVEL SECURITY;
