-- ============================================================
-- Commit 03: Get Reviews Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_member_id INTEGER;
    v_product_id INTEGER;
    v_review_id INTEGER;
    v_other_member_id INTEGER;
    v_empty_member_id INTEGER;
    v_expected_count BIGINT;
    v_actual_count BIGINT;

BEGIN

    -- Prepare eligible test data
    SELECT so.member_id, soi.product_id
    INTO v_member_id, v_product_id
    FROM public.sale_order AS so
    JOIN public.sale_order_item AS soi
        ON so.id = soi.sale_order_id
    WHERE so.status = 'COMPLETED'
      AND NOT EXISTS (
          SELECT 1
          FROM public.review AS r
          WHERE r.member_id = so.member_id
            AND r.product_id = soi.product_id
      )
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No eligible test data found.';
    END IF;


    -- Create a temporary review using Commit 02 function
    v_review_id := public.create_review(
        v_member_id,
        v_product_id,
        5,
        'Temporary review for retrieval testing.'
    );


    -- ========================================================
    -- Test 01: Retrieve newly created review
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_review_id
          AND r.member_id = v_member_id
          AND r.product_id = v_product_id
          AND r.rating = 5
          AND r.content = 'Temporary review for retrieval testing.'
    ) THEN
        RAISE EXCEPTION 'Test 01 FAILED: Review not retrieved.';
    END IF;

    RAISE NOTICE 'Test 01 PASSED: Review retrieved successfully.';


    -- ========================================================
    -- Test 02: Validate member ownership filtering
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.member_id IS DISTINCT FROM v_member_id
    ) THEN
        RAISE EXCEPTION 'Test 02 FAILED: Incorrect member filtering.';
    END IF;

    RAISE NOTICE 'Test 02 PASSED: Member filtering is correct.';


    -- ========================================================
    -- Test 03: Validate total review count
    -- ========================================================

    SELECT COUNT(*)
    INTO v_expected_count
    FROM public.review AS r
    WHERE r.member_id = v_member_id;

    SELECT COUNT(*)
    INTO v_actual_count
    FROM public.get_reviews(v_member_id);

    IF v_expected_count <> v_actual_count THEN
        RAISE EXCEPTION 'Test 03 FAILED: Incorrect review count.';
    END IF;

    RAISE NOTICE 'Test 03 PASSED: All member reviews retrieved.';


    -- ========================================================
    -- Test 04: Validate joined product and member information
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        JOIN public.product AS p
            ON r.product_id = p.id
        JOIN public.member AS m
            ON r.member_id = m.id
        WHERE r.review_id = v_review_id
          AND r.product_name IS NOT DISTINCT FROM p.name::TEXT
          AND r.product_image_url IS NOT DISTINCT FROM p.image_url::TEXT
          AND r.username IS NOT DISTINCT FROM m.username::TEXT
    ) THEN
        RAISE EXCEPTION 'Test 04 FAILED: Incorrect joined information.';
    END IF;

    RAISE NOTICE 'Test 04 PASSED: Product and member information is correct.';


    -- ========================================================
    -- Test 05: Validate zero-comment review
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_review_id
          AND r.comment_count = 0
    ) THEN
        RAISE EXCEPTION 'Test 05 FAILED: Incorrect comment count.';
    END IF;

    RAISE NOTICE 'Test 05 PASSED: Review without comments is included.';


    -- ========================================================
    -- Test 06: Validate comment aggregation
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.comment_count <> (
            SELECT COUNT(*)
            FROM public.comment AS c
            WHERE c.review_id = r.review_id
        )
    ) THEN
        RAISE EXCEPTION 'Test 06 FAILED: Incorrect comment aggregation.';
    END IF;

    RAISE NOTICE 'Test 06 PASSED: Comment aggregation is correct.';


    -- ========================================================
    -- Test 07: Validate invalid member
    -- ========================================================

    BEGIN

        PERFORM public.get_reviews(NULL);

        RAISE EXCEPTION 'Test 07 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Member does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 07 PASSED: Invalid member rejected.';

    END;


    -- ========================================================
    -- Test 08: Validate member without reviews
    -- ========================================================

    SELECT m.id
    INTO v_empty_member_id
    FROM public.member AS m
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.review AS r
        WHERE r.member_id = m.id
    )
    LIMIT 1;

    IF v_empty_member_id IS NOT NULL THEN

        IF EXISTS (
            SELECT 1
            FROM public.get_reviews(v_empty_member_id)
        ) THEN
            RAISE EXCEPTION 'Test 08 FAILED: Expected empty result.';
        END IF;

        RAISE NOTICE 'Test 08 PASSED: Empty result handled correctly.';

    ELSE

        RAISE NOTICE 'Test 08 SKIPPED: No member without reviews.';

    END IF;


    -- ========================================================
    -- Test 09: Validate separation between members
    -- ========================================================

    SELECT m.id
    INTO v_other_member_id
    FROM public.member AS m
    WHERE m.id <> v_member_id
    LIMIT 1;

    IF v_other_member_id IS NOT NULL THEN

        IF EXISTS (
            SELECT 1
            FROM public.get_reviews(v_other_member_id) AS r
            WHERE r.review_id = v_review_id
        ) THEN
            RAISE EXCEPTION 'Test 09 FAILED: Incorrect review isolation.';
        END IF;

        RAISE NOTICE 'Test 09 PASSED: Reviews are separated by member.';

    ELSE

        RAISE NOTICE 'Test 09 SKIPPED: No other member found.';

    END IF;


    -- ========================================================
    -- Test 10: Validate descending review ID order
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM (
            SELECT
                r.review_id,
                LAG(r.review_id) OVER (
                    ORDER BY r.ordinality
                ) AS previous_id
            FROM public.get_reviews(v_member_id)
                WITH ORDINALITY AS r
        ) AS ordered_reviews
        WHERE review_id > previous_id
    ) THEN
        RAISE EXCEPTION 'Test 10 FAILED: Incorrect sorting.';
    END IF;

    RAISE NOTICE 'Test 10 PASSED: Reviews sorted by descending ID.';


    RAISE NOTICE 'All executed get_reviews tests passed.';

END;
$$;

ROLLBACK;