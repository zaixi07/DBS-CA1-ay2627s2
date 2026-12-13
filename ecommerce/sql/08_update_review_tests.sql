-- ============================================================
-- Commit 04: Update Review Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_member_id INTEGER;
    v_product_id INTEGER;
    v_review_id INTEGER;
    v_other_member_id INTEGER;
    v_updated_id INTEGER;
    v_original_created_at TIMESTAMPTZ;
    v_invalid_review_id INTEGER;

BEGIN

    -- ========================================================
    -- Prepare test data
    -- ========================================================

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


    -- Create a temporary review
    v_review_id := public.create_review(
        v_member_id,
        v_product_id,
        5,
        'Original review content.'
    );


    -- Find another member
    SELECT m.id
    INTO v_other_member_id
    FROM public.member AS m
    WHERE m.id <> v_member_id
    LIMIT 1;


    -- Find a non-existent review ID
    SELECT candidate
    INTO v_invalid_review_id
    FROM generate_series(-100, -1) AS g(candidate)
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.review AS r
        WHERE r.id = g.candidate
    )
    LIMIT 1;

    IF v_invalid_review_id IS NULL THEN
        RAISE EXCEPTION 'No invalid review ID available.';
    END IF;


    -- Prepare timestamp test
    UPDATE public.review
    SET updated_at = CURRENT_TIMESTAMP - INTERVAL '1 day'
    WHERE id = v_review_id;

    SELECT created_at
    INTO v_original_created_at
    FROM public.review
    WHERE id = v_review_id;


    -- ========================================================
    -- Test 01: Valid review update
    -- ========================================================

    v_updated_id := public.update_review(
        v_member_id,
        v_review_id,
        4,
        'Updated review content.'
    );

    IF v_updated_id IS DISTINCT FROM v_review_id THEN
        RAISE EXCEPTION 'Test 01 FAILED: Incorrect review ID.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND rating = 4
          AND content = 'Updated review content.'
    ) THEN
        RAISE EXCEPTION 'Test 01 FAILED: Review not updated.';
    END IF;

    RAISE NOTICE 'Test 01 PASSED: Review updated successfully.';


    -- ========================================================
    -- Test 02: Unauthorized update
    -- ========================================================

    IF v_other_member_id IS NOT NULL THEN

        BEGIN

            PERFORM public.update_review(
                v_other_member_id,
                v_review_id,
                1,
                'Unauthorized update.'
            );

            RAISE EXCEPTION 'Test 02 FAILED';

        EXCEPTION
            WHEN raise_exception THEN

                IF SQLERRM <>
                    'You can only update your own reviews.'
                THEN
                    RAISE;
                END IF;

                RAISE NOTICE
                    'Test 02 PASSED: Unauthorized update rejected.';

        END;

    ELSE

        RAISE NOTICE 'Test 02 SKIPPED: No other member found.';

    END IF;


    -- ========================================================
    -- Test 03: Invalid member
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            NULL,
            v_review_id,
            4,
            'Invalid member.'
        );

        RAISE EXCEPTION 'Test 03 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Member does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 03 PASSED: Invalid member rejected.';

    END;


    -- ========================================================
    -- Test 04: Non-existent review
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_invalid_review_id,
            4,
            'Invalid review.'
        );

        RAISE EXCEPTION 'Test 04 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 04 PASSED: Invalid review rejected.';

    END;


    -- ========================================================
    -- Test 05: Rating above maximum
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            6,
            'Invalid rating.'
        );

        RAISE EXCEPTION 'Test 05 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Rating must be between 1 and 5.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 05 PASSED: Rating above 5 rejected.';

    END;


    -- ========================================================
    -- Test 06: Rating below minimum
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            0,
            'Invalid rating.'
        );

        RAISE EXCEPTION 'Test 06 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Rating must be between 1 and 5.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 06 PASSED: Rating below 1 rejected.';

    END;


    -- ========================================================
    -- Test 07: NULL rating
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            NULL,
            'Missing rating.'
        );

        RAISE EXCEPTION 'Test 07 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Rating must be between 1 and 5.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 07 PASSED: NULL rating rejected.';

    END;


    -- ========================================================
    -- Test 08: Whitespace-only content
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            4,
            '    '
        );

        RAISE EXCEPTION 'Test 08 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review content cannot be empty.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 08 PASSED: Empty content rejected.';

    END;


    -- ========================================================
    -- Test 09: NULL content
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            4,
            NULL
        );

        RAISE EXCEPTION 'Test 09 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review content cannot be empty.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 09 PASSED: NULL content rejected.';

    END;


    -- ========================================================
    -- Test 10: Validate updated timestamp
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND updated_at = CURRENT_TIMESTAMP
    ) THEN
        RAISE EXCEPTION 'Test 10 FAILED: Timestamp not updated.';
    END IF;

    RAISE NOTICE 'Test 10 PASSED: Updated timestamp is correct.';


    -- ========================================================
    -- Test 11: Preserve original review information
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND member_id = v_member_id
          AND product_id = v_product_id
          AND created_at IS NOT DISTINCT FROM v_original_created_at
    ) THEN
        RAISE EXCEPTION 'Test 11 FAILED: Original data modified.';
    END IF;

    RAISE NOTICE 'Test 11 PASSED: Original review information preserved.';


    -- ========================================================
    -- Test 12: Validate final data consistency
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND rating = 4
          AND content = 'Updated review content.'
    ) THEN
        RAISE EXCEPTION 'Test 12 FAILED: Data integrity violated.';
    END IF;

    RAISE NOTICE 'Test 12 PASSED: Failed updates did not modify data.';


    RAISE NOTICE 'All executed update_review tests passed.';

END;
$$;

ROLLBACK;