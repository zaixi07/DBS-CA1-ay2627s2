-- ============================================================
-- Commit 04: Update Review Function
-- Purpose: Update an existing review with ownership validation
-- ============================================================

CREATE OR REPLACE FUNCTION public.update_review(
    p_member_id INTEGER,
    p_review_id INTEGER,
    p_rating INTEGER,
    p_content TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INTEGER;
    v_review_id INTEGER;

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
            'You can only update your own reviews.';
    END IF;


    -- 4. Validate rating range
    IF p_rating IS NULL
       OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION
            'Rating must be between 1 and 5.';
    END IF;


    -- 5. Validate review content
    IF p_content IS NULL
       OR p_content !~ '[^[:space:]]' THEN
        RAISE EXCEPTION
            'Review content cannot be empty.';
    END IF;


    -- 6. Update the existing review
    UPDATE public.review AS r
    SET
        rating = p_rating,
        content = TRIM(p_content),
        updated_at = CURRENT_TIMESTAMP
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_review_id;


    -- 7. Handle unexpected update failure
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to update review.';
    END IF;


    -- 8. Return updated review ID
    RETURN v_review_id;

END;
$$;