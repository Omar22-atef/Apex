
BEGIN;

-- Function to automatically update updated_at
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;


-- Set automatic defaults for created_at
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT DISTINCT table_name
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'created_at'
          AND table_name IN (
              'profiles',
              'membership_plans',
              'subscriptions',
              'facilities',
              'bookings',
              'events',
              'event_registrations',
              'guest_invitations',
              'notifications',
              'payments'
          )
    LOOP
        EXECUTE format(
            'ALTER TABLE public.%I
             ALTER COLUMN created_at SET DEFAULT CURRENT_TIMESTAMP',
            tbl.table_name
        );
    END LOOP;
END;
$$;


-- Set automatic defaults and UPDATE triggers
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT DISTINCT table_name
        FROM information_schema.columns
        WHERE table_schema = 'public'
          AND column_name = 'updated_at'
          AND table_name IN (
              'profiles',
              'membership_plans',
              'subscriptions',
              'facilities',
              'bookings',
              'events',
              'event_registrations',
              'guest_invitations',
              'notifications',
              'payments'
          )
    LOOP
        EXECUTE format(
            'ALTER TABLE public.%I
             ALTER COLUMN updated_at SET DEFAULT CURRENT_TIMESTAMP',
            tbl.table_name
        );

        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_set_updated_at
             ON public.%I',
            tbl.table_name
        );

        EXECUTE format(
            'CREATE TRIGGER trg_set_updated_at
             BEFORE UPDATE ON public.%I
             FOR EACH ROW
             EXECUTE FUNCTION public.set_updated_at()',
            tbl.table_name
        );
    END LOOP;
END;
$$;

COMMIT;
