-- Optional on local PostgreSQL. Production uses the Supabase pg_cron extension.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pg_cron;
SELECT cron.schedule('fixilex-expire-positions','*/10 * * * *',$job$
  DELETE FROM fixilex_ops.positions WHERE updated < now() - interval '90 seconds';
  DELETE FROM fixilex_ops.subscriptions s USING public."User" u
    WHERE u.id=s.account AND (s.version<>u."tokenVersion" OR NOT u."isVerified");
$job$);
COMMIT;
SELECT jobname,schedule,active FROM cron.job WHERE jobname='fixilex-expire-positions';
