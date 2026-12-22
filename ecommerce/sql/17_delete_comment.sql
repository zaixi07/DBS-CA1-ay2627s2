-- ============================================================
-- Commit 13: Delete Comment Function
-- Purpose: Delete owned comments while preserving replies
-- ============================================================

CREATE OR REPLACE FUNCTION public.delete_comment(
    p_member_id INTEGER,
    p_comment_id INTEGER
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_owner_id INTEGER;
    v_review_id INTEGER;
    v_parent_comment_id INTEGER;
    v_deleted_comment_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Retrieve the associated review
    SELECT review_id
    INTO v_review_id
    FROM public.comment
    WHERE id = p_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment does not exist.';
    END IF;


    -- 3. Lock the associated review
    -- Maintain consistent lock order with create_comment
    PERFORM 1
    FROM public.review
    WHERE id = v_review_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 4. Retrieve and lock the target comment
    SELECT member_id, parent_comment_id
    INTO v_owner_id, v_parent_comment_id
    FROM public.comment
    WHERE id = p_comment_id
      AND review_id = v_review_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment does not exist.';
    END IF;


    -- 5. Validate comment ownership
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION
            'You can only delete your own comments.';
    END IF;


    -- 6. Reparent direct child comments
    -- Preserve comments written by other members
    UPDATE public.comment
    SET parent_comment_id = v_parent_comment_id
    WHERE parent_comment_id = p_comment_id
      AND review_id = v_review_id;


    -- 7. Delete the target comment only
    DELETE FROM public.comment
    WHERE id = p_comment_id
      AND member_id = p_member_id
    RETURNING id INTO v_deleted_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to delete comment.';
    END IF;


    -- 8. Return deleted comment ID
    RETURN v_deleted_comment_id;

END;
$$;