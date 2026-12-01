-- =====================================================================
-- Module 3: Facility Booking Enhancements (Constraints & Secure RPCs)
-- Timezone: Africa/Cairo
-- Purpose:
--   1. Add DB-level exclusion constraint preventing overlapping active
--      bookings (only if absent, after verifying no existing overlaps).
--   2. Harden prepare_booking() with explicit time/slot validations,
--      Africa/Cairo past-slot validation, active member validation, and
--      caller ownership verification while preserving all original rules.
--   3. Provide RPCs to query occupied slots (active facilities only),
--      create bookings, retrieve user bookings, and cancel eligible
--      bookings safely.
-- =====================================================================

BEGIN;

-- =====================================================================
-- 1. EXTENSION & NON-OVERLAPPING BOOKING EXCLUSION CONSTRAINT
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint c
        WHERE c.conname = 'bookings_no_overlapping_active_slots'
          AND c.conrelid = 'public.bookings'::regclass
    ) THEN
        IF EXISTS (
            SELECT 1
            FROM public.bookings b1
            JOIN public.bookings b2
              ON b1.id < b2.id
             AND b1.facility_id = b2.facility_id
             AND b1.booking_date = b2.booking_date
             AND b1.status <> 'cancelled'
             AND b2.status <> 'cancelled'
             AND b1.start_time < b2.end_time
             AND b1.end_time > b2.start_time
        ) THEN
            RAISE EXCEPTION
                'Cannot add bookings_no_overlapping_active_slots: existing overlapping active bookings found in public.bookings';
        END IF;

        ALTER TABLE public.bookings
            ADD CONSTRAINT bookings_no_overlapping_active_slots
            EXCLUDE USING gist (
                facility_id WITH =,
                tsrange((booking_date + start_time), (booking_date + end_time), '[)') WITH &&
            )
            WHERE (status <> 'cancelled');
    END IF;
END;
$$;


-- =====================================================================
-- 2. HARDEN prepare_booking() TRIGGER FUNCTION
--    (Existing trigger before_booking_insert BEFORE INSERT ON public.bookings
--     remains attached.)
-- =====================================================================

CREATE OR REPLACE FUNCTION public.prepare_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_auth_uid UUID;
    v_cairo_now TIMESTAMP;
    v_facility RECORD;
    v_duration_seconds INTEGER;
    v_slot_seconds INTEGER;
BEGIN
    -- Explicit validation of required booking inputs
    IF NEW.user_id IS NULL THEN
        RAISE EXCEPTION 'User ID is required';
    END IF;

    IF NEW.facility_id IS NULL THEN
        RAISE EXCEPTION 'Facility ID is required';
    END IF;

    IF NEW.booking_date IS NULL
       OR NEW.start_time IS NULL
       OR NEW.end_time IS NULL THEN
        RAISE EXCEPTION 'Booking date, start time, and end time are required';
    END IF;

    IF NEW.end_time <= NEW.start_time THEN
        RAISE EXCEPTION 'Booking end time must be after start time';
    END IF;

    v_auth_uid := (SELECT auth.uid());

    -- Enforce ownership when invoked under a non-admin authenticated session
    IF v_auth_uid IS NOT NULL AND NOT (SELECT public.is_admin()) THEN
        IF NEW.user_id IS DISTINCT FROM v_auth_uid THEN
            RAISE EXCEPTION 'Cannot create booking for another user';
        END IF;
    END IF;

    -- Ensure the booking belongs to an active member profile
    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = NEW.user_id
          AND p.account_status = 'active'
    ) THEN
        RAISE EXCEPTION 'Member account is not active';
    END IF;

    -- Reject bookings in the past using Africa/Cairo local time
    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');
    IF (NEW.booking_date + NEW.start_time) <= v_cairo_now THEN
        RAISE EXCEPTION 'Cannot book a date or time slot in the past';
    END IF;

    -- Lock the facility row to serialize concurrent bookings for this facility
    SELECT
        f.price,
        f.opening_time,
        f.closing_time,
        f.slot_duration_minutes
    INTO v_facility
    FROM public.facilities f
    WHERE f.id = NEW.facility_id
      AND f.is_active = TRUE
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Facility is not available';
    END IF;

    IF v_facility.slot_duration_minutes IS NULL
       OR v_facility.slot_duration_minutes <= 0 THEN
        RAISE EXCEPTION 'Facility slot duration is invalid';
    END IF;

    IF NEW.start_time < v_facility.opening_time
       OR NEW.end_time > v_facility.closing_time THEN
        RAISE EXCEPTION 'Booking time is outside facility working hours';
    END IF;

    v_duration_seconds :=
        EXTRACT(EPOCH FROM (NEW.end_time - NEW.start_time))::INTEGER;

    v_slot_seconds :=
        v_facility.slot_duration_minutes * 60;

    IF MOD(v_duration_seconds, v_slot_seconds) <> 0 THEN
        RAISE EXCEPTION 'Booking duration must match facility slot duration';
    END IF;

    IF MOD(
        EXTRACT(EPOCH FROM (NEW.start_time - v_facility.opening_time))::INTEGER,
        v_slot_seconds
    ) <> 0 THEN
        RAISE EXCEPTION 'Invalid booking start time';
    END IF;

    -- Prevent overlapping active bookings
    IF EXISTS (
        SELECT 1
        FROM public.bookings b
        WHERE b.facility_id = NEW.facility_id
          AND b.booking_date = NEW.booking_date
          AND b.status <> 'cancelled'
          AND NEW.start_time < b.end_time
          AND NEW.end_time > b.start_time
    ) THEN
        RAISE EXCEPTION 'This time slot is already booked';
    END IF;

    -- Calculate price server-side and enforce initial status
    NEW.price :=
        v_facility.price *
        (v_duration_seconds::NUMERIC / v_slot_seconds);

    NEW.status := 'pending';

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.prepare_booking() FROM PUBLIC, anon, authenticated;


-- =====================================================================
-- 3. RPC: GET OCCUPIED SLOTS FOR AN ACTIVE FACILITY & DATE
-- =====================================================================

CREATE OR REPLACE FUNCTION public.get_facility_booked_slots(
    p_facility_id BIGINT,
    p_booking_date DATE
)
RETURNS TABLE (
    start_time TIME,
    end_time TIME
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF (SELECT auth.uid()) IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_facility_id IS NULL OR p_booking_date IS NULL THEN
        RAISE EXCEPTION 'Facility and booking date are required';
    END IF;

    -- Verify the facility exists and is active before returning occupied slots
    IF NOT EXISTS (
        SELECT 1
        FROM public.facilities f
        WHERE f.id = p_facility_id
          AND f.is_active = TRUE
    ) THEN
        RAISE EXCEPTION 'Facility is not available';
    END IF;

    RETURN QUERY
    SELECT
        b.start_time,
        b.end_time
    FROM public.bookings b
    WHERE b.facility_id = p_facility_id
      AND b.booking_date = p_booking_date
      AND b.status <> 'cancelled'
    ORDER BY b.start_time;
END;
$$;

REVOKE ALL ON FUNCTION public.get_facility_booked_slots(BIGINT, DATE) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_facility_booked_slots(BIGINT, DATE) TO authenticated;


-- =====================================================================
-- 4. RPC: CREATE BOOKING FOR AUTHENTICATED USER (SECURITY INVOKER)
-- =====================================================================

CREATE OR REPLACE FUNCTION public.create_booking(
    p_facility_id BIGINT,
    p_booking_date DATE,
    p_start_time TIME,
    p_end_time TIME
)
RETURNS TABLE (
    id UUID,
    user_id UUID,
    facility_id BIGINT,
    facility_name TEXT,
    facility_image_path TEXT,
    booking_date DATE,
    start_time TIME,
    end_time TIME,
    status TEXT,
    price NUMERIC,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_booking_id UUID;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_facility_id IS NULL
       OR p_booking_date IS NULL
       OR p_start_time IS NULL
       OR p_end_time IS NULL THEN
        RAISE EXCEPTION 'Facility, booking date, start time, and end time are required';
    END IF;

    INSERT INTO public.bookings AS bk (
        user_id,
        facility_id,
        booking_date,
        start_time,
        end_time
    )
    VALUES (
        v_user_id,
        p_facility_id,
        p_booking_date,
        p_start_time,
        p_end_time
    )
    RETURNING bk.id INTO v_booking_id;

    RETURN QUERY
    SELECT
        b.id,
        b.user_id,
        b.facility_id,
        f.name AS facility_name,
        f.image_path AS facility_image_path,
        b.booking_date,
        b.start_time,
        b.end_time,
        b.status::TEXT,
        b.price,
        b.created_at
    FROM public.bookings b
    LEFT JOIN public.facilities f ON f.id = b.facility_id
    WHERE b.id = v_booking_id;
END;
$$;

REVOKE ALL ON FUNCTION public.create_booking(BIGINT, DATE, TIME, TIME) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_booking(BIGINT, DATE, TIME, TIME) TO authenticated;


-- =====================================================================
-- 5. RPC: GET AUTHENTICATED USER'S BOOKINGS
-- =====================================================================

CREATE OR REPLACE FUNCTION public.get_my_bookings()
RETURNS TABLE (
    id UUID,
    user_id UUID,
    facility_id BIGINT,
    facility_name TEXT,
    facility_image_path TEXT,
    booking_date DATE,
    start_time TIME,
    end_time TIME,
    status TEXT,
    price NUMERIC,
    is_cancellable BOOLEAN,
    created_at TIMESTAMPTZ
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
        b.id,
        b.user_id,
        b.facility_id,
        f.name AS facility_name,
        f.image_path AS facility_image_path,
        b.booking_date,
        b.start_time,
        b.end_time,
        b.status::TEXT,
        b.price,
        (
            b.status IN ('pending', 'confirmed')
            AND (b.booking_date + b.start_time) > v_cairo_now
        ) AS is_cancellable,
        b.created_at
    FROM public.bookings b
    LEFT JOIN public.facilities f ON f.id = b.facility_id
    WHERE b.user_id = v_user_id
    ORDER BY b.booking_date DESC, b.start_time DESC, b.created_at DESC;
END;
$$;

REVOKE ALL ON FUNCTION public.get_my_bookings() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_bookings() TO authenticated;


-- =====================================================================
-- 6. RPC: CANCEL AN ELIGIBLE BOOKING OWNED BY AUTHENTICATED USER
-- =====================================================================

CREATE OR REPLACE FUNCTION public.cancel_my_booking(
    p_booking_id UUID
)
RETURNS TABLE (
    id UUID,
    status TEXT,
    updated_at TIMESTAMPTZ
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID;
    v_cairo_now TIMESTAMP;
    v_booking RECORD;
BEGIN
    v_user_id := (SELECT auth.uid());
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    IF p_booking_id IS NULL THEN
        RAISE EXCEPTION 'Booking ID is required';
    END IF;

    SELECT
        b.id,
        b.user_id,
        b.status,
        b.booking_date,
        b.start_time
    INTO v_booking
    FROM public.bookings b
    WHERE b.id = p_booking_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Booking not found';
    END IF;

    IF v_booking.user_id IS DISTINCT FROM v_user_id THEN
        RAISE EXCEPTION 'You are not authorized to cancel this booking';
    END IF;

    IF v_booking.status = 'cancelled' THEN
        RAISE EXCEPTION 'This booking is already cancelled';
    END IF;

    IF v_booking.status NOT IN ('pending', 'confirmed') THEN
        RAISE EXCEPTION 'Only upcoming pending or confirmed bookings can be cancelled';
    END IF;

    v_cairo_now := (NOW() AT TIME ZONE 'Africa/Cairo');
    IF (v_booking.booking_date + v_booking.start_time) <= v_cairo_now THEN
        RAISE EXCEPTION 'Past or ongoing bookings cannot be cancelled';
    END IF;

    RETURN QUERY
    UPDATE public.bookings b
    SET status = 'cancelled'
    WHERE b.id = p_booking_id
    RETURNING b.id, b.status::TEXT, b.updated_at;
END;
$$;

REVOKE ALL ON FUNCTION public.cancel_my_booking(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_my_booking(UUID) TO authenticated;

COMMIT;
