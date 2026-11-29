
-- =====================================
-- 1. CREATE PROFILES TABLE
-- =====================================

CREATE TABLE public.profiles (
    id UUID PRIMARY KEY
        REFERENCES auth.users(id)
        ON DELETE CASCADE,

    full_name TEXT NOT NULL,

    phone TEXT UNIQUE,

    image_path TEXT,

    membership_number TEXT UNIQUE,

    role TEXT NOT NULL DEFAULT 'member'
        CHECK (role IN ('member', 'admin')),

    account_status TEXT NOT NULL DEFAULT 'active'
        CHECK (
            account_status IN (
                'active',
                'inactive',
                'suspended'
            )
        ),

    created_at TIMESTAMPTZ DEFAULT NOW(),

    updated_at TIMESTAMPTZ DEFAULT NOW()
);


-- =====================================
-- 2. ENABLE ROW LEVEL SECURITY
-- =====================================

ALTER TABLE public.profiles
ENABLE ROW LEVEL SECURITY;


-- =====================================
-- 3. SELECT POLICY
-- Users can view their own profile
-- =====================================

CREATE POLICY "Users can view own profile"
ON public.profiles
FOR SELECT
TO authenticated
USING (auth.uid() = id);


-- =====================================
-- 4. UPDATE POLICY
-- Users can update their own profile
-- =====================================

REVOKE UPDATE ON public.profiles FROM authenticated;

GRANT UPDATE (
    full_name,
    phone,
    image_path
)
ON public.profiles TO authenticated;

CREATE POLICY "Users can update own profile"
ON public.profiles
FOR UPDATE
TO authenticated
USING (auth.uid() = id)
WITH CHECK (auth.uid() = id);


-- =====================================
-- 5. CREATE FUNCTION
-- Automatically create profile
-- after user registration
-- =====================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    INSERT INTO public.profiles (
        id,
        full_name
    )
    VALUES (
        NEW.id,
        COALESCE(
            NULLIF(NEW.raw_user_meta_data ->> 'full_name', ''),
            'New Member'
        )
    );

    RETURN NEW;

END;
$$;


-- =====================================
-- 6. CREATE AUTH TRIGGER
-- =====================================

CREATE TRIGGER on_auth_user_created
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION public.handle_new_user();
