-- ============================================================
-- Commit 05: Delete Review Function
-- Purpose: Delete a review with ownership validation
--          and cascading removal of associated comments
-- ============================================================

CREATE OR REPLACE FUNCTION public.delete_review(
    p_member_id INTEGER,
    p_review_id INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INTEGER;
    v_deleted_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member AS m
        WHERE m.id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate review existence and lock the record
    SELECT r.member_id
    INTO v_owner_id
    FROM public.review AS r
    WHERE r.id = p_review_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 3. Validate review ownership
    IF v_owner_id IS DISTINCT FROM p_member_id THEN
        RAISE EXCEPTION
            'You can only delete your own reviews.';
    END IF;


    -- 4. Delete the review
    -- Associated comments are removed by ON DELETE CASCADE

    DELETE FROM public.review AS r
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_deleted_id;


    -- 5. Handle unexpected deletion failure
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to delete review.';
    END IF;


    -- 6. Return deleted review ID
    RETURN v_deleted_id;

END;
$$;