
-- =====================================
-- 1. CREATE NOTIFICATIONS TABLE
-- =====================================

CREATE TABLE public.notifications (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    user_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE CASCADE,

    title TEXT NOT NULL,

    message TEXT NOT NULL,

    is_read BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()

);


-- =====================================
-- 2. CREATE INDEX
-- =====================================

CREATE INDEX idx_notifications_user_created
ON public.notifications(user_id, created_at DESC);


-- =====================================
-- 3. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.notifications
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 4. USERS CAN VIEW THEIR OWN NOTIFICATIONS
-- =====================================

CREATE POLICY "Users can view own notifications"
ON public.notifications
FOR SELECT
TO authenticated
USING (
    auth.uid() = user_id
);


-- =====================================
-- 5. USERS CAN MARK THEIR NOTIFICATIONS AS READ
-- =====================================

CREATE POLICY "Users can update own notifications"
ON public.notifications
FOR UPDATE
TO authenticated
USING (
    auth.uid() = user_id
)
WITH CHECK (
    auth.uid() = user_id
);


-- =====================================
-- 6. DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.notifications
FROM anon, authenticated;

GRANT SELECT ON public.notifications
TO authenticated;

GRANT UPDATE (is_read)
ON public.notifications
TO authenticated;
