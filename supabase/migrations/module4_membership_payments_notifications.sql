-- =====================================================================
-- Module 4: Membership, Payments (Stripe) & Notifications
-- Owner: Abdulrahman (membership / payments / notifications)
-- Timezone: Africa/Cairo
--
-- This migration does NOT change any table structure, policy or grant
-- created by other modules. It only adds:
--   1. The 4 membership plans (data, skipped if they already exist)
--   2. A sequence for receipt numbers
--   3. finalize_stripe_payment()  -> called ONLY by Edge Functions
--                                    (service_role) after Stripe confirms
--   4. Notification RPCs for members (delete / clear / expiry reminder)
--   5. A trigger that marks a booking payment as refunded when the
--      booking is cancelled (cancel_my_booking itself is untouched)
--
-- Date convention: subscriptions.end_date is INCLUSIVE
-- (valid until the end of that day), same as ProfileService.
-- =====================================================================

BEGIN;

-- =====================================================================
-- 1. MEMBERSHIP PLANS
-- =====================================================================

INSERT INTO public.membership_plans (
    plan_name,
    price,
    duration_days,
    max_guests_per_month
)
VALUES
    ('Monthly',      49.00,  30, 1),
    ('Quarterly',   129.00,  90, 2),
    ('Semi-Annual', 239.00, 180, 3),
    ('Annual',      449.00, 365, 4)
ON CONFLICT (plan_name) DO NOTHING;


-- =====================================================================
-- 2. RECEIPT NUMBER SEQUENCE
-- =====================================================================

CREATE SEQUENCE IF NOT EXISTS public.payment_receipt_seq START WITH 1001;

REVOKE ALL ON SEQUENCE public.payment_receipt_seq
FROM PUBLIC, anon, authenticated;


-- =====================================================================
-- 3. FINALIZE A SUCCESSFUL STRIPE PAYMENT
--    Called by the `finalize-payment` and `stripe-webhook` Edge Functions
--    only AFTER Stripe reports the PaymentIntent as succeeded.
--    Idempotent: calling it twice for the same PaymentIntent returns the
--    same payment instead of charging/creating anything twice.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.finalize_stripe_payment(
    p_payment_intent_id TEXT,
    p_user_id UUID,
    p_purpose TEXT,
    p_amount NUMERIC,
    p_plan_id BIGINT DEFAULT NULL,
    p_booking_id UUID DEFAULT NULL
)
RETURNS TABLE (
    payment_id UUID,
    receipt_number TEXT,
    subscription_id UUID,
    booking_id UUID,
    already_processed BOOLEAN
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
#variable_conflict use_column
DECLARE
    v_today DATE := (NOW() AT TIME ZONE 'Africa/Cairo')::DATE;
    v_existing RECORD;
    v_plan RECORD;
    v_latest RECORD;
    v_booking RECORD;
    v_start DATE;
    v_end DATE;
    v_subscription_id UUID;
    v_payment_id UUID;
    v_receipt TEXT;
    v_amount_text TEXT;
BEGIN
    IF p_payment_intent_id IS NULL
       OR p_user_id IS NULL
       OR p_purpose IS NULL
       OR p_amount IS NULL THEN
        RAISE EXCEPTION 'Payment intent, user, purpose and amount are required';
    END IF;

    -- Serialize payments of the same member (client + webhook may race).
    PERFORM 1
    FROM public.profiles pr
    WHERE pr.id = p_user_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member not found';
    END IF;

    -- Idempotency: this PaymentIntent was already recorded.
    SELECT p.id, p.receipt_number, p.subscription_id, p.booking_id
    INTO v_existing
    FROM public.payments p
    WHERE p.transaction_reference = p_payment_intent_id;

    IF FOUND THEN
        RETURN QUERY
        SELECT v_existing.id,
               v_existing.receipt_number,
               v_existing.subscription_id,
               v_existing.booking_id,
               TRUE;
        RETURN;
    END IF;

    v_amount_text := to_char(p_amount, 'FM999999990.00');

    -- -----------------------------------------------------------------
    -- Membership (new subscription, renewal or plan change)
    -- -----------------------------------------------------------------
    IF p_purpose = 'subscription' THEN

        SELECT mp.id, mp.plan_name, mp.price, mp.duration_days
        INTO v_plan
        FROM public.membership_plans mp
        WHERE mp.id = p_plan_id
          AND mp.is_active = TRUE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Membership plan is not available';
        END IF;

        IF p_amount <> v_plan.price THEN
            RAISE EXCEPTION 'Paid amount does not match the plan price';
        END IF;

        -- Latest subscription of this member (if any)
        SELECT s.id, s.end_date
        INTO v_latest
        FROM public.subscriptions s
        WHERE s.user_id = p_user_id
        ORDER BY s.end_date DESC, s.created_at DESC
        LIMIT 1;

        -- Still active -> continue the day after the current end date
        -- (no lost days). Expired / none -> start today.
        IF v_latest.id IS NOT NULL AND v_latest.end_date >= v_today THEN
            v_start := v_latest.end_date + 1;
        ELSE
            v_start := v_today;
        END IF;

        v_end := v_start + (v_plan.duration_days - 1);

        INSERT INTO public.subscriptions (
            user_id,
            plan_id,
            start_date,
            end_date,
            previous_subscription_id
        )
        VALUES (
            p_user_id,
            v_plan.id,
            v_start,
            v_end,
            v_latest.id
        )
        RETURNING id INTO v_subscription_id;

        v_receipt := 'RCPT-' || to_char(v_today, 'YYYY') || '-'
            || lpad(nextval('public.payment_receipt_seq')::TEXT, 6, '0');

        INSERT INTO public.payments (
            user_id,
            subscription_id,
            purpose,
            amount,
            status,
            transaction_reference,
            receipt_number
        )
        VALUES (
            p_user_id,
            v_subscription_id,
            'subscription',
            p_amount,
            'paid',
            p_payment_intent_id,
            v_receipt
        )
        RETURNING id INTO v_payment_id;

        INSERT INTO public.notifications (user_id, title, message)
        VALUES (
            p_user_id,
            CASE
                WHEN v_latest.id IS NULL THEN 'Membership activated'
                ELSE 'Membership renewed'
            END,
            format(
                'Payment of $%s received. Your %s membership is valid until %s.',
                v_amount_text,
                v_plan.plan_name,
                to_char(v_end, 'FMMon FMDD, YYYY')
            )
        );

    -- -----------------------------------------------------------------
    -- Facility booking (created as `pending` by create_booking)
    -- -----------------------------------------------------------------
    ELSIF p_purpose = 'booking' THEN

        SELECT b.id,
               b.user_id,
               b.status,
               b.price,
               b.booking_date,
               b.start_time,
               f.name AS facility_name
        INTO v_booking
        FROM public.bookings b
        JOIN public.facilities f ON f.id = b.facility_id
        WHERE b.id = p_booking_id
        FOR UPDATE OF b;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Booking not found';
        END IF;

        IF v_booking.user_id IS DISTINCT FROM p_user_id THEN
            RAISE EXCEPTION 'Booking belongs to another member';
        END IF;

        IF v_booking.status NOT IN ('pending', 'confirmed') THEN
            RAISE EXCEPTION 'Booking is no longer active';
        END IF;

        IF p_amount <> v_booking.price THEN
            RAISE EXCEPTION 'Paid amount does not match the booking price';
        END IF;

        IF EXISTS (
            SELECT 1
            FROM public.payments p
            WHERE p.booking_id = p_booking_id
              AND p.status = 'paid'
        ) THEN
            RAISE EXCEPTION 'Booking is already paid';
        END IF;

        UPDATE public.bookings b
        SET status = 'confirmed'
        WHERE b.id = p_booking_id;

        v_receipt := 'RCPT-' || to_char(v_today, 'YYYY') || '-'
            || lpad(nextval('public.payment_receipt_seq')::TEXT, 6, '0');

        INSERT INTO public.payments (
            user_id,
            booking_id,
            purpose,
            amount,
            status,
            transaction_reference,
            receipt_number
        )
        VALUES (
            p_user_id,
            p_booking_id,
            'booking',
            p_amount,
            'paid',
            p_payment_intent_id,
            v_receipt
        )
        RETURNING id INTO v_payment_id;

        INSERT INTO public.notifications (user_id, title, message)
        VALUES (
            p_user_id,
            'Booking confirmed',
            format(
                '%s on %s at %s is confirmed. Paid $%s.',
                v_booking.facility_name,
                to_char(v_booking.booking_date, 'FMMon FMDD, YYYY'),
                to_char(v_booking.start_time, 'HH12:MI AM'),
                v_amount_text
            )
        );

    ELSE
        RAISE EXCEPTION 'Invalid payment purpose';
    END IF;

    RETURN QUERY
    SELECT v_payment_id,
           v_receipt,
           v_subscription_id,
           CASE WHEN p_purpose = 'booking' THEN p_booking_id END,
           FALSE;
END;
$$;

REVOKE ALL ON FUNCTION public.finalize_stripe_payment(TEXT, UUID, TEXT, NUMERIC, BIGINT, UUID)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.finalize_stripe_payment(TEXT, UUID, TEXT, NUMERIC, BIGINT, UUID)
TO service_role;


-- =====================================================================
-- 4. NOTIFICATION RPCs (members)
--    Reading and marking as read already work through the existing
--    SELECT / UPDATE (is_read) grants.
-- =====================================================================

-- 4.1 Delete one of my notifications
CREATE OR REPLACE FUNCTION public.delete_my_notification(
    p_notification_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := (SELECT auth.uid());
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    DELETE FROM public.notifications n
    WHERE n.id = p_notification_id
      AND n.user_id = v_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_my_notification(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_my_notification(UUID) TO authenticated;


-- 4.2 Delete all of my notifications
CREATE OR REPLACE FUNCTION public.clear_my_notifications()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := (SELECT auth.uid());
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    DELETE FROM public.notifications n
    WHERE n.user_id = v_user_id;
END;
$$;

REVOKE ALL ON FUNCTION public.clear_my_notifications() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.clear_my_notifications() TO authenticated;


-- 4.3 Create a "membership expiring soon" reminder (once per period)
--     Called by the app when the membership screens load.
--     Returns TRUE if a new reminder was created.
CREATE OR REPLACE FUNCTION public.create_my_expiry_reminder()
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_user_id UUID := (SELECT auth.uid());
    v_today DATE := (NOW() AT TIME ZONE 'Africa/Cairo')::DATE;
    v_latest RECORD;
    v_days INT;
BEGIN
    IF v_user_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    SELECT s.end_date, mp.plan_name
    INTO v_latest
    FROM public.subscriptions s
    JOIN public.membership_plans mp ON mp.id = s.plan_id
    WHERE s.user_id = v_user_id
    ORDER BY s.end_date DESC, s.created_at DESC
    LIMIT 1;

    IF NOT FOUND THEN
        RETURN FALSE;
    END IF;

    v_days := v_latest.end_date - v_today;

    IF v_days < 0 OR v_days > 7 THEN
        RETURN FALSE;
    END IF;

    -- Only one reminder per membership period.
    IF EXISTS (
        SELECT 1
        FROM public.notifications n
        WHERE n.user_id = v_user_id
          AND n.title = 'Membership expiring soon'
          AND n.created_at >= (v_latest.end_date - 8)::TIMESTAMPTZ
    ) THEN
        RETURN FALSE;
    END IF;

    INSERT INTO public.notifications (user_id, title, message)
    VALUES (
        v_user_id,
        'Membership expiring soon',
        format(
            'Your %s membership expires %s (%s). Renew now to keep your access.',
            v_latest.plan_name,
            CASE
                WHEN v_days = 0 THEN 'today'
                WHEN v_days = 1 THEN 'tomorrow'
                ELSE 'in ' || v_days || ' days'
            END,
            to_char(v_latest.end_date, 'FMMon FMDD, YYYY')
        )
    );

    RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION public.create_my_expiry_reminder() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_my_expiry_reminder() TO authenticated;


-- =====================================================================
-- 5. REFUND WHEN A PAID BOOKING IS CANCELLED
--    Works with the existing cancel_my_booking() and admin status
--    updates without modifying them. The actual Stripe refund is issued
--    by the `refund-booking-payment` Edge Function.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.handle_cancelled_booking_payment()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_amount NUMERIC;
BEGIN
    UPDATE public.payments p
    SET status = 'refunded'
    WHERE p.booking_id = NEW.id
      AND p.status = 'paid'
    RETURNING p.amount INTO v_amount;

    IF v_amount IS NOT NULL THEN
        INSERT INTO public.notifications (user_id, title, message)
        VALUES (
            NEW.user_id,
            'Payment refunded',
            format(
                'Your booking on %s was cancelled. $%s will be refunded to your card.',
                to_char(NEW.booking_date, 'FMMon FMDD, YYYY'),
                to_char(v_amount, 'FM999999990.00')
            )
        );
    END IF;

    RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.handle_cancelled_booking_payment()
FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS after_booking_cancelled_refund ON public.bookings;

CREATE TRIGGER after_booking_cancelled_refund
AFTER UPDATE OF status ON public.bookings
FOR EACH ROW
WHEN (NEW.status = 'cancelled' AND OLD.status IS DISTINCT FROM 'cancelled')
EXECUTE FUNCTION public.handle_cancelled_booking_payment();

COMMIT;
