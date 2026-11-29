
-- =========================================
-- 1. REMOVE EXPLICIT COLUMN GRANTS
-- =========================================

REVOKE ALL PRIVILEGES (full_name, phone, image_path)
ON TABLE public.profiles FROM anon, authenticated;

REVOKE ALL PRIVILEGES (user_id, facility_id, booking_date, start_time, end_time)
ON TABLE public.bookings FROM authenticated;

REVOKE ALL PRIVILEGES (event_id, user_id)
ON TABLE public.event_registrations FROM authenticated;

REVOKE ALL PRIVILEGES (member_id, guest_name, guest_phone, visit_date)
ON TABLE public.guest_invitations FROM authenticated;

REVOKE ALL PRIVILEGES (is_read)
ON TABLE public.notifications FROM authenticated;


-- =========================================
-- 2. REMOVE TABLE-LEVEL GRANTS
-- =========================================

REVOKE ALL PRIVILEGES ON TABLE
    public.profiles,
    public.membership_plans,
    public.subscriptions,
    public.facilities,
    public.bookings,
    public.events,
    public.event_registrations,
    public.guest_invitations,
    public.notifications,
    public.payments
FROM anon, authenticated;


-- =========================================
-- 3. PROFILES
-- =========================================

GRANT SELECT ON TABLE public.profiles
TO authenticated;

GRANT UPDATE (full_name, phone, image_path)
ON TABLE public.profiles
TO authenticated;


-- =========================================
-- 4. MEMBERSHIP PLANS
-- =========================================

GRANT SELECT ON TABLE public.membership_plans
TO authenticated;


-- =========================================
-- 5. SUBSCRIPTIONS
-- =========================================

GRANT SELECT ON TABLE public.subscriptions
TO authenticated;


-- =========================================
-- 6. FACILITIES
-- =========================================

GRANT SELECT ON TABLE public.facilities
TO authenticated;


-- =========================================
-- 7. BOOKINGS
-- =========================================

GRANT SELECT ON TABLE public.bookings
TO authenticated;

GRANT INSERT (
    user_id,
    facility_id,
    booking_date,
    start_time,
    end_time
)
ON TABLE public.bookings
TO authenticated;


-- =========================================
-- 8. EVENTS
-- =========================================

GRANT SELECT ON TABLE public.events
TO authenticated;


-- =========================================
-- 9. EVENT REGISTRATIONS
-- =========================================

GRANT SELECT ON TABLE public.event_registrations
TO authenticated;

GRANT INSERT (event_id, user_id)
ON TABLE public.event_registrations
TO authenticated;


-- =========================================
-- 10. GUEST INVITATIONS
-- =========================================

GRANT SELECT ON TABLE public.guest_invitations
TO authenticated;

GRANT INSERT (
    member_id,
    guest_name,
    guest_phone,
    visit_date
)
ON TABLE public.guest_invitations
TO authenticated;


-- =========================================
-- 11. NOTIFICATIONS
-- =========================================

GRANT SELECT ON TABLE public.notifications
TO authenticated;

GRANT UPDATE (is_read)
ON TABLE public.notifications
TO authenticated;


-- =========================================
-- 12. PAYMENTS
-- =========================================

GRANT SELECT ON TABLE public.payments
TO authenticated;

-- ========================================
-- update permission
GRANT UPDATE (full_name, phone, image_path)
ON TABLE public.profiles
TO authenticated;