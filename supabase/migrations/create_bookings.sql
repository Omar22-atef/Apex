
-- =====================================
-- 1. CREATE BOOKINGS TABLE
-- =====================================

CREATE TABLE public.bookings (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    facility_id BIGINT NOT NULL
        REFERENCES public.facilities(id)
        ON DELETE RESTRICT,

    booking_date DATE NOT NULL,

    start_time TIME NOT NULL,

    end_time TIME NOT NULL,

    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            status IN (
                'pending',
                'confirmed',
                'cancelled',
                'completed'
            )
        ),

    price NUMERIC(10,2) NOT NULL
        CHECK (price >= 0),

    created_at TIMESTAMPTZ DEFAULT NOW(),

    updated_at TIMESTAMPTZ DEFAULT NOW(),

    CONSTRAINT valid_booking_time
        CHECK (end_time > start_time)

);


-- =====================================
-- 2. CREATE INDEXES
-- =====================================

CREATE INDEX idx_bookings_user_id
ON public.bookings(user_id);

CREATE INDEX idx_bookings_facility_date
ON public.bookings(facility_id, booking_date);


-- =====================================
-- 3. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.bookings
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 4. USERS CAN VIEW THEIR OWN BOOKINGS
-- =====================================

CREATE POLICY "Users can view own bookings"
ON public.bookings
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);


-- =====================================
-- 5. USERS CAN CREATE THEIR OWN BOOKINGS
-- =====================================

CREATE POLICY "Users can create own bookings"
ON public.bookings
FOR INSERT
TO authenticated
WITH CHECK (auth.uid() = user_id);


-- =====================================
-- 6. SET DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.bookings FROM anon, authenticated;

GRANT SELECT ON public.bookings TO authenticated;

GRANT INSERT (
    user_id,
    facility_id,
    booking_date,
    start_time,
    end_time
)
ON public.bookings TO authenticated;


-- =====================================
-- 7. AUTOMATICALLY SET BOOKING PRICE
-- AND INITIAL STATUS
-- =====================================

CREATE OR REPLACE FUNCTION public.prepare_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_facility RECORD;
    v_duration_seconds INTEGER;
    v_slot_seconds INTEGER;
BEGIN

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

    -- Prevent overlapping bookings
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

    -- Calculate price based on number of slots
    NEW.price :=
        v_facility.price *
        (v_duration_seconds::NUMERIC / v_slot_seconds);

    -- New bookings always start as pending
    NEW.status := 'pending';

    RETURN NEW;

END;
$$;


-- =====================================
-- 8. CREATE BOOKING TRIGGER
-- =====================================

CREATE TRIGGER before_booking_insert
BEFORE INSERT ON public.bookings
FOR EACH ROW
EXECUTE FUNCTION public.prepare_booking();
