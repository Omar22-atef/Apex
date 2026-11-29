
BEGIN;

-- ==========================================
-- 1. CREATE STORAGE BUCKETS
-- ==========================================

INSERT INTO storage.buckets
    (id, name, public, file_size_limit, allowed_mime_types)
VALUES
    (
        'profile-images',
        'profile-images',
        FALSE,
        5242880,
        ARRAY['image/jpeg', 'image/png', 'image/webp']
    ),
    (
        'facility-images',
        'facility-images',
        TRUE,
        10485760,
        ARRAY['image/jpeg', 'image/png', 'image/webp']
    ),
    (
        'event-images',
        'event-images',
        TRUE,
        10485760,
        ARRAY['image/jpeg', 'image/png', 'image/webp']
    )
ON CONFLICT (id)
DO UPDATE SET
    name = EXCLUDED.name,
    public = EXCLUDED.public,
    file_size_limit = EXCLUDED.file_size_limit,
    allowed_mime_types = EXCLUDED.allowed_mime_types;


-- ==========================================
-- 2. PROFILE IMAGES POLICIES
-- Path format: user-uuid/avatar.jpg
-- ==========================================

DROP POLICY IF EXISTS "Users and admins can view profile images"
ON storage.objects;

CREATE POLICY "Users and admins can view profile images"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'profile-images'
    AND (
        (storage.foldername(name))[1] = (SELECT auth.uid()::text)
        OR (SELECT public.is_admin())
    )
);


DROP POLICY IF EXISTS "Users and admins can upload profile images"
ON storage.objects;

CREATE POLICY "Users and admins can upload profile images"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'profile-images'
    AND (
        (storage.foldername(name))[1] = (SELECT auth.uid()::text)
        OR (SELECT public.is_admin())
    )
);


DROP POLICY IF EXISTS "Users and admins can update profile images"
ON storage.objects;

CREATE POLICY "Users and admins can update profile images"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'profile-images'
    AND (
        (storage.foldername(name))[1] = (SELECT auth.uid()::text)
        OR (SELECT public.is_admin())
    )
)
WITH CHECK (
    bucket_id = 'profile-images'
    AND (
        (storage.foldername(name))[1] = (SELECT auth.uid()::text)
        OR (SELECT public.is_admin())
    )
);


DROP POLICY IF EXISTS "Users and admins can delete profile images"
ON storage.objects;

CREATE POLICY "Users and admins can delete profile images"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'profile-images'
    AND (
        (storage.foldername(name))[1] = (SELECT auth.uid()::text)
        OR (SELECT public.is_admin())
    )
);


-- ==========================================
-- 3. FACILITY IMAGES POLICIES
-- Admin manages files.
-- Public can view through public URLs.
-- ==========================================

DROP POLICY IF EXISTS "Admins can list facility images"
ON storage.objects;

CREATE POLICY "Admins can list facility images"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'facility-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can upload facility images"
ON storage.objects;

CREATE POLICY "Admins can upload facility images"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'facility-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can update facility images"
ON storage.objects;

CREATE POLICY "Admins can update facility images"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'facility-images'
    AND (SELECT public.is_admin())
)
WITH CHECK (
    bucket_id = 'facility-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can delete facility images"
ON storage.objects;

CREATE POLICY "Admins can delete facility images"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'facility-images'
    AND (SELECT public.is_admin())
);


-- ==========================================
-- 4. EVENT IMAGES POLICIES
-- Admin manages files.
-- Public can view through public URLs.
-- ==========================================

DROP POLICY IF EXISTS "Admins can list event images"
ON storage.objects;

CREATE POLICY "Admins can list event images"
ON storage.objects
FOR SELECT
TO authenticated
USING (
    bucket_id = 'event-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can upload event images"
ON storage.objects;

CREATE POLICY "Admins can upload event images"
ON storage.objects
FOR INSERT
TO authenticated
WITH CHECK (
    bucket_id = 'event-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can update event images"
ON storage.objects;

CREATE POLICY "Admins can update event images"
ON storage.objects
FOR UPDATE
TO authenticated
USING (
    bucket_id = 'event-images'
    AND (SELECT public.is_admin())
)
WITH CHECK (
    bucket_id = 'event-images'
    AND (SELECT public.is_admin())
);


DROP POLICY IF EXISTS "Admins can delete event images"
ON storage.objects;

CREATE POLICY "Admins can delete event images"
ON storage.objects
FOR DELETE
TO authenticated
USING (
    bucket_id = 'event-images'
    AND (SELECT public.is_admin())
);

COMMIT;
