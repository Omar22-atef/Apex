
-- =====================================
-- 1. CREATE EVENT REGISTRATIONS TABLE
-- =====================================

CREATE TABLE public.event_registrations (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    event_id BIGINT NOT NULL
        REFERENCES public.events(id)
        ON DELETE RESTRICT,

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    registration_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    status TEXT NOT NULL DEFAULT 'registered'
        CHECK (
            status IN (
                'registered',
                'cancelled',
                'attended'
            )
        ),

    -- Prevent duplicate registrations
    CONSTRAINT unique_event_registration
        UNIQUE (event_id, user_id)

);


-- =====================================
-- 2. CREATE INDEX
-- =====================================

CREATE INDEX idx_event_registrations_user_id
ON public.event_registrations(user_id);


-- =====================================
-- 3. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.event_registrations
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 4. USERS CAN VIEW THEIR OWN REGISTRATIONS
-- =====================================

CREATE POLICY "Users can view own event registrations"
ON public.event_registrations
FOR SELECT
TO authenticated
USING (
    auth.uid() = user_id
);


-- =====================================
-- 5. USERS CAN REGISTER THEMSELVES
-- IN PUBLISHED EVENTS
-- =====================================

CREATE POLICY "Users can register themselves"
ON public.event_registrations
FOR INSERT
TO authenticated
WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
        SELECT 1
        FROM public.events e
        WHERE e.id = event_id
          AND e.status = 'published'
    )
);


-- =====================================
-- 6. SET DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.event_registrations
FROM anon, authenticated;

GRANT SELECT ON public.event_registrations
TO authenticated;

GRANT INSERT (event_id, user_id)
ON public.event_registrations
TO authenticated;


-- =====================================
-- 7. CHECK EVENT CAPACITY
-- AND PREVENT OVERBOOKING
-- =====================================

CREATE OR REPLACE FUNCTION public.check_event_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_capacity INT;
    v_event_status TEXT;
    v_registered_count INT;
BEGIN

    SELECT e.capacity, e.status
    INTO v_capacity, v_event_status
    FROM public.events e
    WHERE e.id = NEW.event_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event does not exist';
    END IF;

    IF v_event_status <> 'published' THEN
        RAISE EXCEPTION 'Event is not open for registration';
    END IF;

    SELECT COUNT(*)
    INTO v_registered_count
    FROM public.event_registrations er
    WHERE er.event_id = NEW.event_id
      AND er.status IN ('registered', 'attended');

    IF v_registered_count >= v_capacity THEN
        RAISE EXCEPTION 'Event capacity is full';
    END IF;

    NEW.status := 'registered';

    RETURN NEW;
-- =====================================
-- 1. CREATE EVENT REGISTRATIONS TABLE
-- =====================================

CREATE TABLE public.event_registrations (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    event_id BIGINT NOT NULL
        REFERENCES public.events(id)
        ON DELETE RESTRICT,

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    registration_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    status TEXT NOT NULL DEFAULT 'registered'
        CHECK (
            status IN (
                'registered',
                'cancelled',
                'attended'
            )
        ),

    -- Prevent duplicate registrations
    CONSTRAINT unique_event_registration
        UNIQUE (event_id, user_id)

);


-- =====================================
-- 2. CREATE INDEX
-- =====================================

CREATE INDEX idx_event_registrations_user_id
ON public.event_registrations(user_id);


-- =====================================
-- 3. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.event_registrations
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 4. USERS CAN VIEW THEIR OWN REGISTRATIONS
-- =====================================

CREATE POLICY "Users can view own event registrations"
ON public.event_registrations
FOR SELECT
TO authenticated
USING (
    auth.uid() = user_id
);


-- =====================================
-- 5. USERS CAN REGISTER THEMSELVES
-- IN PUBLISHED EVENTS
-- =====================================

CREATE POLICY "Users can register themselves"
ON public.event_registrations
FOR INSERT
TO authenticated
WITH CHECK (
    auth.uid() = user_id
    AND EXISTS (
        SELECT 1
        FROM public.events e
        WHERE e.id = event_id
          AND e.status = 'published'
    )
);


-- =====================================
-- 6. SET DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.event_registrations
FROM anon, authenticated;

GRANT SELECT ON public.event_registrations
TO authenticated;

GRANT INSERT (event_id, user_id)
ON public.event_registrations
TO authenticated;


-- =====================================
-- 7. CHECK EVENT CAPACITY
-- AND PREVENT OVERBOOKING
-- =====================================

CREATE OR REPLACE FUNCTION public.check_event_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_capacity INT;
    v_event_status TEXT;
    v_registered_count INT;
BEGIN

    SELECT e.capacity, e.status
    INTO v_capacity, v_event_status
    FROM public.events e
    WHERE e.id = NEW.event_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event does not exist';
    END IF;

    IF v_event_status <> 'published' THEN
        RAISE EXCEPTION 'Event is not open for registration';
    END IF;

    SELECT COUNT(*)
    INTO v_registered_count
    FROM public.event_registrations er
    WHERE er.event_id = NEW.event_id
      AND er.status IN ('registered', 'attended');

    IF v_registered_count >= v_capacity THEN
        RAISE EXCEPTION 'Event capacity is full';
    END IF;

    NEW.status := 'registered';

    RETURN NEW;

END;
$$;


-- =====================================
-- 8. CREATE TRIGGER
-- =====================================

CREATE TRIGGER before_event_registration_insert
BEFORE INSERT ON public.event_registrations
FOR EACH ROW
EXECUTE FUNCTION public.check_event_capacity();


END;
$$;


-- =====================================
-- 8. CREATE TRIGGER
-- =====================================

CREATE TRIGGER before_event_registration_insert
BEFORE INSERT ON public.event_registrations
FOR EACH ROW
EXECUTE FUNCTION public.check_event_capacity();
