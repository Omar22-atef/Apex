
BEGIN;

-- =====================================================
-- 1. SECURE ADMIN CHECK FUNCTION
-- =====================================================

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profiles p
        WHERE p.id = (SELECT auth.uid())
          AND p.role = 'admin'
          AND p.account_status = 'active'
    );
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC;
REVOKE ALL ON FUNCTION public.is_admin() FROM anon;

GRANT EXECUTE ON FUNCTION public.is_admin()
TO authenticated;


-- =====================================================
-- 2. ENSURE RLS IS ENABLED
-- =====================================================

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.membership_plans ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.facilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_registrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.guest_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;


-- =====================================================
-- 3. ADMIN DATABASE GRANTS
-- =====================================================

-- Membership Plans: Full management
GRANT INSERT, UPDATE, DELETE
ON TABLE public.membership_plans
TO authenticated;

-- Facilities: Full management
GRANT INSERT, UPDATE, DELETE
ON TABLE public.facilities
TO authenticated;

-- Events: Full management
GRANT INSERT, UPDATE, DELETE
ON TABLE public.events
TO authenticated;

-- Profiles: Admin can edit basic profile data.
-- Do NOT grant role or account_status updates.
GRANT UPDATE (full_name, phone, image_path)
ON TABLE public.profiles
TO authenticated;

-- Bookings: Admin can update booking status only.
GRANT UPDATE (status)
ON TABLE public.bookings
TO authenticated;

-- Event Registrations: Admin can update registration status only.
GRANT UPDATE (status)
ON TABLE public.event_registrations
TO authenticated;

-- Guest Invitations: Admin can update status and check-in time.
GRANT UPDATE (status)
ON TABLE public.guest_invitations
TO authenticated;

-- Notifications: Admin can create notifications for users.
GRANT INSERT (user_id, title, message)
ON TABLE public.notifications
TO authenticated;

-- Subscriptions and Payments remain read-only for Admin.
-- Their sensitive writes must use a trusted backend.


-- =====================================================
-- 4. PROFILES POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all profiles"
ON public.profiles;

CREATE POLICY "Admins can view all profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update profiles"
ON public.profiles;

CREATE POLICY "Admins can update profiles"
ON public.profiles
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


-- =====================================================
-- 5. MEMBERSHIP PLANS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all membership plans"
ON public.membership_plans;

CREATE POLICY "Admins can view all membership plans"
ON public.membership_plans
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can insert membership plans"
ON public.membership_plans;

CREATE POLICY "Admins can insert membership plans"
ON public.membership_plans
FOR INSERT
TO authenticated
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update membership plans"
ON public.membership_plans;

CREATE POLICY "Admins can update membership plans"
ON public.membership_plans
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can delete membership plans"
ON public.membership_plans;

CREATE POLICY "Admins can delete membership plans"
ON public.membership_plans
FOR DELETE
TO authenticated
USING ((SELECT public.is_admin()));


-- =====================================================
-- 6. FACILITIES POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all facilities"
ON public.facilities;

CREATE POLICY "Admins can view all facilities"
ON public.facilities
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can insert facilities"
ON public.facilities;

CREATE POLICY "Admins can insert facilities"
ON public.facilities
FOR INSERT
TO authenticated
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update facilities"
ON public.facilities;

CREATE POLICY "Admins can update facilities"
ON public.facilities
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can delete facilities"
ON public.facilities;

CREATE POLICY "Admins can delete facilities"
ON public.facilities
FOR DELETE
TO authenticated
USING ((SELECT public.is_admin()));


-- =====================================================
-- 7. EVENTS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all events"
ON public.events;

CREATE POLICY "Admins can view all events"
ON public.events
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can insert events"
ON public.events;

CREATE POLICY "Admins can insert events"
ON public.events
FOR INSERT
TO authenticated
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update events"
ON public.events;

CREATE POLICY "Admins can update events"
ON public.events
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can delete events"
ON public.events;

CREATE POLICY "Admins can delete events"
ON public.events
FOR DELETE
TO authenticated
USING ((SELECT public.is_admin()));


-- =====================================================
-- 8. BOOKINGS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all bookings"
ON public.bookings;

CREATE POLICY "Admins can view all bookings"
ON public.bookings
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update booking status"
ON public.bookings;

CREATE POLICY "Admins can update booking status"
ON public.bookings
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


-- =====================================================
-- 9. EVENT REGISTRATIONS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all event registrations"
ON public.event_registrations;

CREATE POLICY "Admins can view all event registrations"
ON public.event_registrations
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update event registration status"
ON public.event_registrations;

CREATE POLICY "Admins can update event registration status"
ON public.event_registrations
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


-- =====================================================
-- 10. GUEST INVITATIONS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all guest invitations"
ON public.guest_invitations;

CREATE POLICY "Admins can view all guest invitations"
ON public.guest_invitations
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can update guest invitations"
ON public.guest_invitations;

CREATE POLICY "Admins can update guest invitations"
ON public.guest_invitations
FOR UPDATE
TO authenticated
USING ((SELECT public.is_admin()))
WITH CHECK ((SELECT public.is_admin()));


-- =====================================================
-- 11. SUBSCRIPTIONS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all subscriptions"
ON public.subscriptions;

CREATE POLICY "Admins can view all subscriptions"
ON public.subscriptions
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


-- =====================================================
-- 12. NOTIFICATIONS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all notifications"
ON public.notifications;

CREATE POLICY "Admins can view all notifications"
ON public.notifications
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


DROP POLICY IF EXISTS "Admins can insert notifications"
ON public.notifications;

CREATE POLICY "Admins can insert notifications"
ON public.notifications
FOR INSERT
TO authenticated
WITH CHECK ((SELECT public.is_admin()));


-- =====================================================
-- 13. PAYMENTS POLICIES
-- =====================================================

DROP POLICY IF EXISTS "Admins can view all payments"
ON public.payments;

CREATE POLICY "Admins can view all payments"
ON public.payments
FOR SELECT
TO authenticated
USING ((SELECT public.is_admin()));


-- =====================================================
-- 14. VERIFICATION
-- =====================================================

SELECT
    tablename,
    COUNT(*) FILTER (
        WHERE policyname LIKE 'Admins can%'
    ) AS admin_policy_count
FROM pg_policies
WHERE schemaname = 'public'
GROUP BY tablename
ORDER BY tablename;

COMMIT;
