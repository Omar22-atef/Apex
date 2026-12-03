-- =====================================================================
-- Admin: suspend / re-activate a member
--
-- Why: admins are (correctly) NOT allowed to UPDATE profiles.account_status
-- directly (see admin_permissions.sql). The admin app calls this RPC instead.
--
-- Rules enforced inside the function:
--   * caller must be an active admin (public.is_admin())
--   * only accounts with role = 'member' can be changed (never admins)
--   * only the values 'active' and 'suspended' are accepted
--
-- Run this once in: Supabase Dashboard -> SQL Editor.
-- =====================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.admin_set_member_status(
    p_user_id UUID,
    p_status  TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NOT (SELECT public.is_admin()) THEN
        RAISE EXCEPTION 'Only admins can change a member status'
            USING ERRCODE = '42501';
    END IF;

    IF p_status IS NULL OR p_status NOT IN ('active', 'suspended') THEN
        RAISE EXCEPTION 'Invalid status. Use active or suspended';
    END IF;

    UPDATE public.profiles p
    SET account_status = p_status
    WHERE p.id = p_user_id
      AND p.role = 'member';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Member not found';
    END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_set_member_status(UUID, TEXT)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION public.admin_set_member_status(UUID, TEXT)
TO authenticated;

COMMIT;