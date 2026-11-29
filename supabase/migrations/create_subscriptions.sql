
-- =====================================
-- CREATE SUBSCRIPTIONS TABLE
-- =====================================

CREATE TABLE public.subscriptions (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    plan_id BIGINT NOT NULL
        REFERENCES public.membership_plans(id)
        ON DELETE RESTRICT,

    start_date DATE NOT NULL,

    end_date DATE NOT NULL,

    previous_subscription_id UUID
        REFERENCES public.subscriptions(id)
        ON DELETE SET NULL,

    created_at TIMESTAMPTZ DEFAULT NOW(),

    -- End date must be after or equal to start date
    CONSTRAINT valid_subscription_dates
        CHECK (end_date >= start_date)

);


-- =====================================
-- CREATE INDEXES
-- =====================================

CREATE INDEX idx_subscriptions_user_id
ON public.subscriptions(user_id);

CREATE INDEX idx_subscriptions_plan_id
ON public.subscriptions(plan_id);


-- =====================================
-- ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.subscriptions
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- USERS CAN VIEW THEIR OWN SUBSCRIPTIONS
-- =====================================

CREATE POLICY "Users can view own subscriptions"
ON public.subscriptions
FOR SELECT
TO authenticated
USING (
    auth.uid() = user_id
);
