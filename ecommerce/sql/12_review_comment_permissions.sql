-- ============================================================
-- Commit 08: Application Database Permissions
-- Purpose: Grant required privileges to the application role
-- ============================================================

-- Review table permissions
GRANT SELECT, INSERT, UPDATE, DELETE
ON TABLE public.review
TO zaixi;

-- Comment table permissions
GRANT SELECT, INSERT, DELETE
ON TABLE public.comment
TO zaixi;

-- Review sequence permissions
GRANT USAGE, SELECT
ON SEQUENCE public.review_id_seq
TO zaixi;

-- Comment sequence permissions
GRANT USAGE, SELECT
ON SEQUENCE public.comment_id_seq
TO zaixi;

-- Required for preserving comment hierarchy
GRANT UPDATE (parent_comment_id)
ON TABLE public.comment
TO ecommerce_user;