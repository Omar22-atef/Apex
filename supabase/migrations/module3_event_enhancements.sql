-- =====================================================================
-- Module 3: Events & Event Registrations Enhancements (Secure RPCs)
-- Timezone: Africa/Cairo
-- Purpose:
--   1. Harden check_event_capacity() to reject registrations once an event
--      starts (Africa/Cairo), enforce ownership, and require active profile.
--   2. Provide RPCs to retrieve published events and event details with
--      server-computed registered_count, remaining_seats, and user status.
--   3. Provide atomic RPCs to register (including re-registration after
--      cancellation, which updates registration_date on the existing row),
--      view own registrations, and cancel eligible registrations before the
--      event starts.
-- =====================================================================

BEGIN;

-- =====================================================================
-- 1. HARDEN check_event_capacity() TRIGGER FUNCTION
--    (Existing trigger before_event_registration_insert BEFORE INSERT ON
--     public.event_registrations remains attached.)
-- =====================================================================

CREATE OR REPLACE FUNCTION public.check_event_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_auth_uid UUID;
    v_cairo_now TIMESTAMP;
    v_capacity INT;
    v_event_status TEXT;
    v_event_date DATE;
    v_start_time TIME;
    v_registered_count INT;
BEGIN
    IF NEW.user_id IS NULL THEN
        RAISE EXCEPTION 'User ID is required';
    END IF;

    IF NEW.event_id IS NULL THEN
        RAISE EXCEPTION 'Event ID is required';
    END IF;

    v_auth_uid := (SELECT auth.uid());

    -- Enforce ownership when invoked under a non-admin authenticated session
    IF v_auth_uid IS NOT NULL AND NOT (SELECT public.is_admin()) THEN
        IF NEW.user_id IS DISTINCT FROM v_auth_uid THEN
            RAISE EXCEPTION 'Cannot register another user for an event';
        END IF;
    END IF;

    -- Ensure member profile exists and is active
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = NEW.user_id
          AND p.account_status = 'active'
    ) THEN
        RAISE EXCEPTION 'Member account is not active';
    END IF;

    -- Lock the event row to serialize concurrent registration checks
    SELECT
        e.capacity,
        e.status,
        e.event_date,
        e.start_time
    INTO
        v_capacity,
        v_event_status,
        v_event_date,
        v_start_time
    FROM public.events e
    WHERE e.id = NEW.event_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event does not exist';
    END IF;

    IF v_event_status <> 'published' THEN
        RAISE EXCEPTION 'Event is not open for registration';
    END IF;

    -- Registration closes once the event starts (Africa/Cairo)
    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');
    IF (v_event_date + v_start_time) <= v_cairo_now THEN
        RAISE EXCEPTION 'Registration is closed because the event has already started';
    END IF;

    SELECT COUNT(*)::INT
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

REVOKE ALL ON FUNCTION public.check_event_capacity() FROM PUBLIC, anon, authenticated;


-- =====================================================================
-- 2. RPC: LIST UPCOMING PUBLISHED EVENTS WITH CAPACITY & USER STATUS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.get_published_events()
RETURNS TABLE (
    id BIGINT,
    title TEXT,
    description TEXT,
    image_path TEXT,
    event_date DATE,
    start_time TIME,
    end_time TIME,
    capacity INT,
    facility_id BIGINT,
    facility_name TEXT,
    status TEXT,
    registered_count INT,
    remaining_seats INT,
    has_started BOOLEAN,
    is_registered BOOLEAN,
    my_registration_id UUID,
    my_registration_status TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');

    RETURN QUERY
    SELECT
        e.id,
        e.title,
        e.description,
        e.image_path,
        e.event_date,
        e.start_time,
        e.end_time,
        e.capacity,
        e.facility_id,
        f.name AS facility_name,
        e.status::TEXT,
        COALESCE(cnt.total_registered, 0)::INT AS registered_count,
        GREATEST(e.capacity - COALESCE(cnt.total_registered, 0), 0)::INT AS remaining_seats,
        ((e.event_date + e.start_time) <= v_cairo_now) AS has_started,
        ((my_reg.status IN ('registered', 'attended')) IS TRUE) AS is_registered,
        my_reg.id AS my_registration_id,
        my_reg.status::TEXT AS my_registration_status
    FROM public.events e
    LEFT JOIN public.facilities f ON f.id = e.facility_id
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS total_registered
        FROM public.event_registrations er
        WHERE er.event_id = e.id
          AND er.status IN ('registered', 'attended')
    ) cnt ON TRUE
    LEFT JOIN public.event_registrations my_reg
        ON my_reg.event_id = e.id
       AND my_reg.user_id = v_user_id
    WHERE e.status = 'published'
      AND (e.event_date + e.start_time) > v_cairo_now
    ORDER BY e.event_date ASC, e.start_time ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_published_events() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_published_events() TO authenticated;


-- =====================================================================
-- 3. RPC: GET PUBLISHED EVENT DETAILS WITH CAPACITY & USER STATUS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.get_event_details(
    p_event_id BIGINT
)
RETURNS TABLE (
    id BIGINT,
    title TEXT,
    description TEXT,
    image_path TEXT,
    event_date DATE,
    start_time TIME,
    end_time TIME,
    capacity INT,
    facility_id BIGINT,
    facility_name TEXT,
    status TEXT,
    registered_count INT,
    remaining_seats INT,
    has_started BOOLEAN,
    is_registered BOOLEAN,
    my_registration_id UUID,
    my_registration_status TEXT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_event_id IS NULL THEN
        RAISE EXCEPTION 'Event ID is required';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');

    RETURN QUERY
    SELECT
        e.id,
        e.title,
        e.description,
        e.image_path,
        e.event_date,
        e.start_time,
        e.end_time,
        e.capacity,
        e.facility_id,
        f.name AS facility_name,
        e.status::TEXT,
        COALESCE(cnt.total_registered, 0)::INT AS registered_count,
        GREATEST(e.capacity - COALESCE(cnt.total_registered, 0), 0)::INT AS remaining_seats,
        ((e.event_date + e.start_time) <= v_cairo_now) AS has_started,
        ((my_reg.status IN ('registered', 'attended')) IS TRUE) AS is_registered,
        my_reg.id AS my_registration_id,
        my_reg.status::TEXT AS my_registration_status
    FROM public.events e
    LEFT JOIN public.facilities f ON f.id = e.facility_id
    LEFT JOIN LATERAL (
        SELECT COUNT(*)::INT AS total_registered
        FROM public.event_registrations er
        WHERE er.event_id = e.id
          AND er.status IN ('registered', 'attended')
    ) cnt ON TRUE
    LEFT JOIN public.event_registrations my_reg
        ON my_reg.event_id = e.id
       AND my_reg.user_id = v_user_id
    WHERE e.id = p_event_id
      AND e.status = 'published';
END;
$$;

REVOKE ALL ON FUNCTION public.get_event_details(BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_event_details(BIGINT) TO authenticated;


-- =====================================================================
-- 4. RPC: GET AUTHENTICATED USER'S EVENT REGISTRATIONS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.get_my_event_registrations()
RETURNS TABLE (
    id UUID,
    event_id BIGINT,
    user_id UUID,
    registration_date TIMESTAMPTZ,
    status TEXT,
    event_title TEXT,
    event_description TEXT,
    event_image_path TEXT,
    event_date DATE,
    start_time TIME,
    end_time TIME,
    event_status TEXT,
    facility_id BIGINT,
    facility_name TEXT,
    has_started BOOLEAN,
    is_cancellable BOOLEAN
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');

    RETURN QUERY
    SELECT
        er.id,
        er.event_id,
        er.user_id,
        er.registration_date,
        er.status::TEXT,
        e.title AS event_title,
        e.description AS event_description,
        e.image_path AS event_image_path,
        e.event_date,
        e.start_time,
        e.end_time,
        e.status::TEXT AS event_status,
        e.facility_id,
        f.name AS facility_name,
        ((e.event_date + e.start_time) <= v_cairo_now) AS has_started,
        -- Consistent with cancel_my_event_registration(): members can cancel any
        -- 'registered' row before event start time (Africa/Cairo), even if an
        -- administrator subsequently marked the event as 'cancelled'.
        (
            er.status = 'registered'
            AND (e.event_date + e.start_time) > v_cairo_now
        ) AS is_cancellable
    FROM public.event_registrations er
    JOIN public.events e ON e.id = er.event_id
    LEFT JOIN public.facilities f ON f.id = e.facility_id
    WHERE er.user_id = v_user_id
    ORDER BY e.event_date DESC, e.start_time DESC, er.registration_date DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_event_registrations() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_event_registrations() TO authenticated;


-- =====================================================================
-- 5. RPC: ATOMIC EVENT REGISTRATION (SUPPORTS RE-REGISTRATION)
--    Note: Re-registering after a prior cancellation re-activates the
--    existing (event_id, user_id) row and updates registration_date = NOW(),
--    preserving unique_event_registration without extra history tables/columns.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.register_for_event(
    p_event_id BIGINT
)
RETURNS TABLE (
    id UUID,
    event_id BIGINT,
    user_id UUID,
    registration_date TIMESTAMPTZ,
    status TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
    v_event RECORD;
    v_has_existing_reg BOOLEAN := FALSE;
    v_existing_reg_id UUID;
    v_existing_reg_status TEXT;
    v_registered_count INT;
    v_reg_id UUID;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_event_id IS NULL THEN
        RAISE EXCEPTION 'Event ID is required';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = v_user_id
          AND p.account_status = 'active'
    ) THEN
        RAISE EXCEPTION 'Member account is not active';
    END IF;

    -- Lock the event row to guarantee atomic capacity enforcement under concurrency
    SELECT
        e.id,
        e.status,
        e.capacity,
        e.event_date,
        e.start_time
    INTO v_event
    FROM public.events e
    WHERE e.id = p_event_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event not found';
    END IF;

    IF v_event.status <> 'published' THEN
        RAISE EXCEPTION 'Event is not open for registration';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');
    IF (v_event.event_date + v_event.start_time) <= v_cairo_now THEN
        RAISE EXCEPTION 'Registration is closed because the event has already started';
    END IF;

    -- Look up and lock any existing registration row for (p_event_id, v_user_id);
    -- store FOUND immediately before running any subsequent queries.
    SELECT
        er.id,
        er.status::TEXT
    INTO
        v_existing_reg_id,
        v_existing_reg_status
    FROM public.event_registrations er
    WHERE er.event_id = p_event_id
      AND er.user_id = v_user_id
    FOR UPDATE;

    v_has_existing_reg := FOUND;

    IF v_has_existing_reg AND v_existing_reg_status IN ('registered', 'attended') THEN
        RAISE EXCEPTION 'You are already registered for this event';
    END IF;

    -- Count active registrations while the event row lock is held
    SELECT COUNT(*)::INT
    INTO v_registered_count
    FROM public.event_registrations er
    WHERE er.event_id = p_event_id
      AND er.status IN ('registered', 'attended');

    IF v_registered_count >= v_event.capacity THEN
        RAISE EXCEPTION 'Event capacity is full';
    END IF;

    IF v_has_existing_reg AND v_existing_reg_status = 'cancelled' THEN
        -- Re-activate cancelled registration row and refresh registration_date
        UPDATE public.event_registrations er
        SET status = 'registered',
            registration_date = NOW()
        WHERE er.id = v_existing_reg_id
        RETURNING er.id INTO v_reg_id;
    ELSE
        INSERT INTO public.event_registrations AS er (
            event_id,
            user_id
        )
        VALUES (
            p_event_id,
            v_user_id
        )
        RETURNING er.id INTO v_reg_id;
    END IF;

    RETURN QUERY
    SELECT
        er.id,
        er.event_id,
        er.user_id,
        er.registration_date,
        er.status::TEXT
    FROM public.event_registrations er
    WHERE er.id = v_reg_id;
END;
$$;

REVOKE ALL ON FUNCTION public.register_for_event(BIGINT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.register_for_event(BIGINT) TO authenticated;


-- =====================================================================
-- 6. RPC: CANCEL AN ELIGIBLE EVENT REGISTRATION BEFORE EVENT STARTS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.cancel_my_event_registration(
    p_registration_id UUID
)
RETURNS TABLE (
    id UUID,
    event_id BIGINT,
    status TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
    v_reg RECORD;
    v_event RECORD;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_registration_id IS NULL THEN
        RAISE EXCEPTION 'Registration ID is required';
    END IF;

    SELECT
        er.id,
        er.user_id,
        er.event_id,
        er.status
    INTO v_reg
    FROM public.event_registrations er
    WHERE er.id = p_registration_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Registration not found';
    END IF;

    IF v_reg.user_id IS DISTINCT FROM v_user_id THEN
        RAISE EXCEPTION 'You are not authorized to cancel this registration';
    END IF;

    IF v_reg.status = 'cancelled' THEN
        RAISE EXCEPTION 'Registration is already cancelled';
    END IF;

    IF v_reg.status <> 'registered' THEN
        RAISE EXCEPTION 'Only active registrations can be cancelled';
    END IF;

    SELECT
        e.event_date,
        e.start_time
    INTO v_event
    FROM public.events e
    WHERE e.id = v_reg.event_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Event not found';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');
    IF (v_event.event_date + v_event.start_time) <= v_cairo_now THEN
        RAISE EXCEPTION 'Cannot cancel registration because the event has already started';
    END IF;

    RETURN QUERY
    UPDATE public.event_registrations er
    SET status = 'cancelled'
    WHERE er.id = p_registration_id
    RETURNING er.id, er.event_id, er.status::TEXT;
END;
$$;

REVOKE ALL ON FUNCTION public.cancel_my_event_registration(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_my_event_registration(UUID) TO authenticated;

COMMIT;
