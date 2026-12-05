-- =====================================================================
-- Module 4b: Immediate membership upgrades
-- Owner: Abdulrahman (membership / payments)
--
-- Changes ONLY public.finalize_stripe_payment() (no tables, no policies).
--
-- Before: any new plan started after the current one ended.
-- Now:
--   * Upgrade (active member buys a more expensive plan):
--       starts TODAY, end date = current end date + new plan duration,
--       the period in effect today is closed yesterday.
--       -> guest passes / benefits of the new plan apply immediately,
--          no paid days are lost.
--   * Renewal (same plan) or cheaper plan: starts the day after the
--     current end date (unchanged).
--   * New / expired member: starts today (unchanged).
-- =====================================================================

BEGIN;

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
    v_current RECORD;
    v_is_upgrade BOOLEAN := FALSE;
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

        -- Subscription with the furthest end date (includes paid renewals).
        SELECT s.id, s.end_date
        INTO v_latest
        FROM public.subscriptions s
        WHERE s.user_id = p_user_id
        ORDER BY s.end_date DESC, s.created_at DESC
        LIMIT 1;

        -- Subscription in effect today (most recent purchase wins).
        SELECT s.id, s.plan_id, mp.price AS plan_price
        INTO v_current
        FROM public.subscriptions s
        JOIN public.membership_plans mp ON mp.id = s.plan_id
        WHERE s.user_id = p_user_id
          AND s.start_date <= v_today
          AND s.end_date >= v_today
        ORDER BY s.created_at DESC
        LIMIT 1;

        -- Upgrade = active member buys a MORE EXPENSIVE plan.
        v_is_upgrade := v_current.id IS NOT NULL
            AND v_current.plan_id <> v_plan.id
            AND v_plan.price > v_current.plan_price;

        IF v_is_upgrade THEN
            -- Upgrade starts TODAY (more guest passes etc. right away).
            -- Remaining paid days are kept: new days are added after the
            -- current end date.
            v_start := v_today;
            v_end := v_latest.end_date + v_plan.duration_days;

            -- Close the period(s) in effect today.
            UPDATE public.subscriptions s
            SET end_date = v_today - 1
            WHERE s.user_id = p_user_id
              AND s.start_date < v_today
              AND s.end_date >= v_today;
        ELSIF v_latest.id IS NOT NULL AND v_latest.end_date >= v_today THEN
            -- Renewal / cheaper plan: starts the day after the current end
            -- date (no lost days).
            v_start := v_latest.end_date + 1;
            v_end := v_start + (v_plan.duration_days - 1);
        ELSE
            -- New member or expired membership: starts today.
            v_start := v_today;
            v_end := v_start + (v_plan.duration_days - 1);
        END IF;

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
            CASE WHEN v_is_upgrade THEN v_current.id ELSE v_latest.id END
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
                WHEN v_is_upgrade THEN 'Membership upgraded'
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

COMMIT;
