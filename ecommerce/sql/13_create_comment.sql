-- ============================================================
-- Commit 11: Create Comment Function
-- Purpose: Create top-level comments and nested replies
-- ============================================================

CREATE OR REPLACE FUNCTION public.create_comment(
    p_member_id INTEGER,
    p_review_id INTEGER,
    p_content TEXT,
    p_parent_comment_id INTEGER DEFAULT NULL
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_author_id INTEGER;
    v_parent_review_id INTEGER;
    v_parent_member_id INTEGER;
    v_comment_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate review existence
    SELECT member_id
    INTO v_review_author_id
    FROM public.review
    WHERE id = p_review_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 3. Validate comment content
    IF p_content IS NULL
       OR p_content !~ '[^[:space:]]'
    THEN
        RAISE EXCEPTION 'Comment content cannot be empty.';
    END IF;


    -- 4. Validate top-level comment
    IF p_parent_comment_id IS NULL THEN

        -- Review authors cannot comment directly
        -- on their own reviews
        IF p_member_id = v_review_author_id THEN
            RAISE EXCEPTION
                'You cannot comment directly on your own review.';
        END IF;

    ELSE

        -- 5. Validate parent comment existence
        SELECT review_id, member_id
        INTO v_parent_review_id, v_parent_member_id
        FROM public.comment
        WHERE id = p_parent_comment_id
        FOR KEY SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Parent comment does not exist.';
        END IF;


        -- 6. Ensure parent belongs to the same review
        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION
                'Parent comment must belong to the same review.';
        END IF;


        -- 7. Review authors may only reply to
        -- comments written by other members
        IF p_member_id = v_review_author_id
           AND p_member_id = v_parent_member_id
        THEN
            RAISE EXCEPTION
                'Review authors can only reply to comments from other members.';
        END IF;

    END IF;


    -- 8. Insert the comment
    INSERT INTO public.comment (
        review_id,
        member_id,
        parent_comment_id,
        content
    )
    VALUES (
        p_review_id,
        p_member_id,
        p_parent_comment_id,
        TRIM(p_content)
    )
    RETURNING id INTO v_comment_id;


    -- 9. Return the newly created comment ID
    RETURN v_comment_id;

END;
$$;