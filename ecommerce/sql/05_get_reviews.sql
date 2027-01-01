-- ============================================================
-- Commit 03: Get Reviews Function
-- Purpose: Retrieve all reviews belonging to a member
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_reviews(
    p_member_id INTEGER
)
RETURNS TABLE (
    review_id INTEGER,
    member_id INTEGER,
    username TEXT,
    product_id INTEGER,
    product_name TEXT,
    product_image_url TEXT,
    rating INTEGER,
    content TEXT,
    comment_count BIGINT
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member AS m
        WHERE m.id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Retrieve reviews with related information
    RETURN QUERY
    SELECT
        r.id::INTEGER,
        r.member_id::INTEGER,
        m.username::TEXT,
        r.product_id::INTEGER,
        p.name::TEXT,
        p.image_url::TEXT,
        r.rating::INTEGER,
        r.content::TEXT,
        COUNT(c.id)::BIGINT
    FROM public.review AS r

    INNER JOIN public.member AS m
        ON r.member_id = m.id

    INNER JOIN public.product AS p
        ON r.product_id = p.id

    LEFT JOIN public.comment AS c
        ON r.id = c.review_id

    -- 3. Retrieve only the specified member's reviews
    WHERE r.member_id = p_member_id

    -- 4. Aggregate associated comments
    GROUP BY
        r.id,
        r.member_id,
        m.username,
        r.product_id,
        p.name,
        p.image_url,
        r.rating,
        r.content

    -- 5. Display recently inserted reviews first
    ORDER BY r.id DESC;

END;
$$;