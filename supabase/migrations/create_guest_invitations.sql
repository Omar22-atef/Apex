
-- =====================================
-- CREATE GUEST INVITATIONS TABLE
-- =====================================

CREATE TABLE public.guest_invitations (

    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    member_id UUID NOT NULL
        REFERENCES public.profiles(id)
        ON DELETE RESTRICT,

    guest_name TEXT NOT NULL,

    guest_phone TEXT NOT NULL,

    visit_date DATE NOT NULL,

    invitation_code TEXT NOT NULL UNIQUE
        DEFAULT upper(
            substr(
                replace(gen_random_uuid()::TEXT, '-', ''),
                1,
                12
            )
        ),

    status TEXT NOT NULL DEFAULT 'active'
        CHECK (
            status IN ('active', 'inactive')
        ),

    created_at TIMESTAMPTZ DEFAULT NOW()

);


-- =====================================
-- CREATE INDEXES
-- =====================================

CREATE INDEX idx_guest_invitations_member_id
ON public.guest_invitations(member_id);

CREATE INDEX idx_guest_invitations_visit_date
ON public.guest_invitations(visit_date);


-- =====================================
-- ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.guest_invitations
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- USERS CAN VIEW THEIR OWN INVITATIONS
-- =====================================

CREATE POLICY "Users can view own invitations"
ON public.guest_invitations
FOR SELECT
TO authenticated
USING (
    auth.uid() = member_id
);


-- =====================================
-- USERS CAN CREATE THEIR OWN INVITATIONS
-- =====================================

CREATE POLICY "Users can create own invitations"
ON public.guest_invitations
FOR INSERT
TO authenticated
WITH CHECK (
    auth.uid() = member_id
);


-- =====================================
-- DATABASE PERMISSIONS
-- =====================================

REVOKE ALL ON public.guest_invitations
FROM anon, authenticated;

GRANT SELECT ON public.guest_invitations
TO authenticated;

GRANT INSERT (
    member_id,
    guest_name,
    guest_phone,
    visit_date
)
ON public.guest_invitations
TO authenticated;
