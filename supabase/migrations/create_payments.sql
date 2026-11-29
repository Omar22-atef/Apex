
-- =====================================
-- 1. CREATE PAYMENTS TABLE
-- =====================================

CREATE TABLE public.payments (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    subscription_id UUID
        REFERENCES public.subscriptions(id)
        ON DELETE RESTRICT,

    booking_id UUID
        REFERENCES public.bookings(id)
        ON DELETE RESTRICT,

    purpose TEXT NOT NULL
        CHECK (
            purpose IN ('subscription', 'booking')
        ),

    amount NUMERIC(10,2) NOT NULL
        CHECK (amount >= 0),

    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (
            status IN (
                'pending',
                'paid',
                'failed',
                'cancelled',
                'refunded'
            )
        ),

    transaction_reference TEXT UNIQUE,

    receipt_number TEXT UNIQUE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    -- Payment must belong to either a subscription
    -- or a booking, but not both.
    CONSTRAINT valid_payment_reference
    CHECK (
        (
            purpose = 'subscription'
            AND subscription_id IS NOT NULL
            AND booking_id IS NULL
        )
        OR
        (
            purpose = 'booking'
            AND booking_id IS NOT NULL
            AND subscription_id IS NULL
        )
    )
);


-- =====================================
-- 2. CREATE INDEXES
-- =====================================

CREATE INDEX idx_payments_user_id
ON public.payments(user_id);

CREATE INDEX idx_payments_subscription_id
ON public.payments(subscription_id);

CREATE INDEX idx_payments_booking_id
ON public.payments(booking_id);


-- =====================================
-- 3. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.payments
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 4. USERS CAN VIEW THEIR OWN PAYMENTS
-- =====================================

CREATE POLICY "Users can view own payments"
ON public.payments
FOR SELECT
TO authenticated
USING (
    auth.uid() = user_id
);


-- =====================================
-- 5. DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.payments
FROM anon, authenticated;

GRANT SELECT ON public.payments
TO authenticated;
