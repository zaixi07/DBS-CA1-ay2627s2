-- ============================================================
-- Commit 02: Create Review Function
-- Purpose: Create a product review with business validation
-- ============================================================

CREATE OR REPLACE FUNCTION public.create_review(
    p_member_id INTEGER,
    p_product_id INTEGER,
    p_rating INTEGER,
    p_review_text TEXT
)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate product existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.product
        WHERE id = p_product_id
    ) THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;


    -- 3. Validate rating range
    IF p_rating IS NULL
       OR p_rating NOT BETWEEN 1 AND 5 THEN

        RAISE EXCEPTION
            'Rating must be between 1 and 5.';

    END IF;


    -- 4. Validate review content
    IF p_review_text IS NULL
       OR p_review_text !~ '[^[:space:]]' THEN

        RAISE EXCEPTION
            'Review content cannot be empty.';

    END IF;


    -- 5. Validate completed purchase
    IF NOT EXISTS (
        SELECT 1
        FROM public.sale_order AS so
        INNER JOIN public.sale_order_item AS soi
            ON so.id = soi.sale_order_id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN

        RAISE EXCEPTION
            'Only products from completed orders can be reviewed.';

    END IF;


    -- 6. Prevent duplicate reviews
    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE member_id = p_member_id
          AND product_id = p_product_id
    ) THEN

        RAISE EXCEPTION
            'You have already reviewed this product.';

    END IF;


    -- 7. Insert new review
    BEGIN

        INSERT INTO public.review (
            member_id,
            product_id,
            rating,
            content
        )
        VALUES (
            p_member_id,
            p_product_id,
            p_rating,
            TRIM(p_review_text)
        )
        RETURNING id INTO v_review_id;

    EXCEPTION

        -- Handle concurrent duplicate submissions
        WHEN unique_violation THEN

            IF EXISTS (
                SELECT 1
                FROM public.review
                WHERE member_id = p_member_id
                  AND product_id = p_product_id
            ) THEN

                RAISE EXCEPTION
                    'You have already reviewed this product.';

            ELSE
                RAISE;
            END IF;

    END;


    -- 8. Return newly created review ID
    RETURN v_review_id;

END;
$$;