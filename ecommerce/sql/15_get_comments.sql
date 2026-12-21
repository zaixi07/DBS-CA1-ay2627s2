-- ============================================================
-- Commit 12: Get Comments Function
-- Purpose: Retrieve hierarchical comments using Recursive CTE
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_comments(
    p_review_id INTEGER
)
RETURNS TABLE (
    comment_id INTEGER,
    review_id INTEGER,
    member_id INTEGER,
    username TEXT,
    parent_comment_id INTEGER,
    content TEXT,
    depth INTEGER,
    comment_path INTEGER[]
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN

    -- 1. Validate review existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.review AS r
        WHERE r.id = p_review_id
    ) THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 2. Retrieve hierarchical comments
    RETURN QUERY

    WITH RECURSIVE comment_tree AS (

        -- Anchor member: retrieve top-level comments
        SELECT
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username::TEXT AS username,
            c.parent_comment_id,
            c.content::TEXT AS content,
            0 AS depth,
            ARRAY[c.id] AS comment_path

        FROM public.comment AS c

        INNER JOIN public.member AS m
            ON c.member_id = m.id

        WHERE c.review_id = p_review_id
          AND c.parent_comment_id IS NULL


        UNION ALL


        -- Recursive member: retrieve nested replies
        SELECT
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username::TEXT AS username,
            c.parent_comment_id,
            c.content::TEXT AS content,
            ct.depth + 1,
            ct.comment_path || c.id

        FROM public.comment AS c

        INNER JOIN comment_tree AS ct
            ON c.parent_comment_id = ct.comment_id

        INNER JOIN public.member AS m
            ON c.member_id = m.id

        WHERE c.review_id = p_review_id

          -- Prevent infinite recursion caused by cyclic data
          AND NOT (c.id = ANY(ct.comment_path))

    )

    -- 3. Return comments in hierarchical order
    SELECT
        ct.comment_id,
        ct.review_id,
        ct.member_id,
        ct.username,
        ct.parent_comment_id,
        ct.content,
        ct.depth,
        ct.comment_path

    FROM comment_tree AS ct

    ORDER BY ct.comment_path;

END;
$$;