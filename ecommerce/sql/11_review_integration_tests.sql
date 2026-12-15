-- ============================================================
-- Commit 06: Review CRUD Integration Tests
-- Purpose: Verify the complete review lifecycle,
--          business rules and database consistency
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_member_id INTEGER;
    v_product_id INTEGER;
    v_other_member_id INTEGER;

    v_review_id INTEGER;
    v_updated_id INTEGER;
    v_deleted_id INTEGER;
    v_recreated_id INTEGER;

    v_initial_count BIGINT;
    v_current_count BIGINT;

    v_test RECORD;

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
    ORDER BY so.id, soi.product_id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No eligible test data found.';
    END IF;


    -- Find another member for ownership tests
    SELECT m.id
    INTO v_other_member_id
    FROM public.member AS m
    WHERE m.id <> v_member_id
    ORDER BY m.id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'No second member found for testing.';
    END IF;


    -- Record initial review count
    SELECT COUNT(*)
    INTO v_initial_count
    FROM public.review
    WHERE member_id = v_member_id;


    RAISE NOTICE '========================================';
    RAISE NOTICE 'REVIEW CRUD INTEGRATION TESTS';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Test member ID: %', v_member_id;
    RAISE NOTICE 'Test product ID: %', v_product_id;


    -- ========================================================
    -- Test 01: Create a valid review
    -- ========================================================

    v_review_id := public.create_review(
        v_member_id,
        v_product_id,
        5,
        'Integration test: original review.'
    );

    IF v_review_id IS NULL THEN
        RAISE EXCEPTION 'Test 01 FAILED: No review ID returned.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND member_id = v_member_id
          AND product_id = v_product_id
          AND rating = 5
          AND content = 'Integration test: original review.'
    ) THEN
        RAISE EXCEPTION 'Test 01 FAILED: Incorrect inserted data.';
    END IF;

    RAISE NOTICE 'Test 01 PASSED: Review created successfully.';


    -- ========================================================
    -- Test 02: Retrieve the newly created review
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_review_id
          AND r.product_id = v_product_id
          AND r.rating = 5
          AND r.content = 'Integration test: original review.'
    ) THEN
        RAISE EXCEPTION 'Test 02 FAILED: Created review not retrieved.';
    END IF;

    RAISE NOTICE 'Test 02 PASSED: Created review retrieved.';


    -- ========================================================
    -- Test 03: Verify review count after creation
    -- ========================================================

    SELECT COUNT(*)
    INTO v_current_count
    FROM public.get_reviews(v_member_id);

    IF v_current_count <> v_initial_count + 1 THEN
        RAISE EXCEPTION 'Test 03 FAILED: Incorrect review count.';
    END IF;

    RAISE NOTICE 'Test 03 PASSED: Review count increased correctly.';


    -- ========================================================
    -- Test 04: Prevent duplicate review creation
    -- ========================================================

    BEGIN

        PERFORM public.create_review(
            v_member_id,
            v_product_id,
            4,
            'Duplicate integration review.'
        );

        RAISE EXCEPTION 'Test 04 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
                'You have already reviewed this product.'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 04 PASSED: Duplicate review rejected.';

    END;


    -- ========================================================
    -- Test 05: Verify member-specific retrieval
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_reviews(v_other_member_id) AS r
        WHERE r.review_id = v_review_id
    ) THEN
        RAISE EXCEPTION 'Test 05 FAILED: Incorrect member filtering.';
    END IF;

    RAISE NOTICE 'Test 05 PASSED: Member-specific retrieval verified.';


    -- ========================================================
    -- Test 06: Update the review
    -- ========================================================

    v_updated_id := public.update_review(
        v_member_id,
        v_review_id,
        3,
        'Integration test: updated review.'
    );

    IF v_updated_id IS DISTINCT FROM v_review_id THEN
        RAISE EXCEPTION 'Test 06 FAILED: Incorrect updated ID.';
    END IF;

    RAISE NOTICE 'Test 06 PASSED: Review updated successfully.';


    -- ========================================================
    -- Test 07: Retrieve updated review
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_review_id
          AND r.rating = 3
          AND r.content = 'Integration test: updated review.'
    ) THEN
        RAISE EXCEPTION 'Test 07 FAILED: Updated data not retrieved.';
    END IF;

    RAISE NOTICE 'Test 07 PASSED: Updated review retrieved.';


    -- ========================================================
    -- Test 08: Rating boundary validation
    -- ========================================================

    FOR v_test IN
        SELECT *
        FROM (
            VALUES
                (1),
                (5)
        ) AS valid_ratings(rating)
    LOOP

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            v_test.rating,
            'Boundary rating test.'
        );

        IF NOT EXISTS (
            SELECT 1
            FROM public.get_reviews(v_member_id) AS r
            WHERE r.review_id = v_review_id
              AND r.rating = v_test.rating
        ) THEN
            RAISE EXCEPTION
                'Test 08 FAILED: Valid boundary rating % rejected.',
                v_test.rating;
        END IF;

    END LOOP;

    RAISE NOTICE 'Test 08 PASSED: Rating boundaries 1 and 5 accepted.';


    -- ========================================================
    -- Test 09: Reject invalid ratings
    -- ========================================================

    FOR v_test IN
        SELECT *
        FROM (
            VALUES
                (-1),
                (0),
                (6),
                (100),
                (NULL::INTEGER)
        ) AS invalid_ratings(rating)
    LOOP

        BEGIN

            PERFORM public.update_review(
                v_member_id,
                v_review_id,
                v_test.rating,
                'Invalid boundary rating.'
            );

            RAISE EXCEPTION 'Test 09 FAILED';

        EXCEPTION
            WHEN raise_exception THEN

                IF SQLERRM <>
                    'Rating must be between 1 and 5.'
                THEN
                    RAISE;
                END IF;

        END;

    END LOOP;

    RAISE NOTICE 'Test 09 PASSED: All invalid ratings rejected.';


    -- ========================================================
    -- Test 10: Reject unauthorized update
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_other_member_id,
            v_review_id,
            1,
            'Unauthorized update.'
        );

        RAISE EXCEPTION 'Test 10 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
                'You can only update your own reviews.'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 10 PASSED: Unauthorized update rejected.';

    END;


    -- ========================================================
    -- Test 11: Reject unauthorized deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            v_other_member_id,
            v_review_id
        );

        RAISE EXCEPTION 'Test 11 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
                'You can only delete your own reviews.'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 11 PASSED: Unauthorized deletion rejected.';

    END;


    -- ========================================================
    -- Test 12: Verify data after rejected operations
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND member_id = v_member_id
          AND product_id = v_product_id
          AND rating = 5
          AND content = 'Boundary rating test.'
    ) THEN
        RAISE EXCEPTION 'Test 12 FAILED: Data integrity violated.';
    END IF;

    RAISE NOTICE 'Test 12 PASSED: Rejected operations preserved data.';


    -- ========================================================
    -- Test 13: Delete the review
    -- ========================================================

    v_deleted_id := public.delete_review(
        v_member_id,
        v_review_id
    );

    IF v_deleted_id IS DISTINCT FROM v_review_id THEN
        RAISE EXCEPTION 'Test 13 FAILED: Incorrect deleted ID.';
    END IF;

    RAISE NOTICE 'Test 13 PASSED: Review deleted successfully.';


    -- ========================================================
    -- Test 14: Verify deleted review is no longer retrievable
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_review_id
    ) THEN
        RAISE EXCEPTION 'Test 14 FAILED: Deleted review still retrieved.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
    ) THEN
        RAISE EXCEPTION 'Test 14 FAILED: Review still exists.';
    END IF;

    RAISE NOTICE 'Test 14 PASSED: Deleted review is no longer retrievable.';


    -- ========================================================
    -- Test 15: Reject update after deletion
    -- ========================================================

    BEGIN

        PERFORM public.update_review(
            v_member_id,
            v_review_id,
            4,
            'Update deleted review.'
        );

        RAISE EXCEPTION 'Test 15 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 15 PASSED: Update after deletion rejected.';

    END;


    -- ========================================================
    -- Test 16: Recreate review after deletion
    -- ========================================================

    v_recreated_id := public.create_review(
        v_member_id,
        v_product_id,
        4,
        'Integration test: recreated review.'
    );

    IF v_recreated_id IS NULL
       OR v_recreated_id = v_review_id THEN

        RAISE EXCEPTION 'Test 16 FAILED: Invalid recreated review ID.';

    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_reviews(v_member_id) AS r
        WHERE r.review_id = v_recreated_id
          AND r.product_id = v_product_id
          AND r.rating = 4
          AND r.content = 'Integration test: recreated review.'
    ) THEN
        RAISE EXCEPTION 'Test 16 FAILED: Recreated review not retrieved.';
    END IF;

    RAISE NOTICE 'Test 16 PASSED: Review recreated after deletion.';


    -- ========================================================
    -- Test 17: Verify final database consistency
    -- ========================================================

    PERFORM public.delete_review(
        v_member_id,
        v_recreated_id
    );

    SELECT COUNT(*)
    INTO v_current_count
    FROM public.review
    WHERE member_id = v_member_id;

    IF v_current_count <> v_initial_count THEN
        RAISE EXCEPTION 'Test 17 FAILED: Incorrect final review count.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE id IN (v_review_id, v_recreated_id)
    ) THEN
        RAISE EXCEPTION 'Test 17 FAILED: Temporary reviews remain.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE review_id IN (v_review_id, v_recreated_id)
    ) THEN
        RAISE EXCEPTION 'Test 17 FAILED: Orphan comments detected.';
    END IF;

    RAISE NOTICE 'Test 17 PASSED: Final database consistency verified.';


    -- ========================================================
    -- Final test summary
    -- ========================================================

    RAISE NOTICE '========================================';
    RAISE NOTICE 'ALL 17 INTEGRATION TESTS PASSED';
    RAISE NOTICE 'Review CRUD lifecycle verified.';
    RAISE NOTICE 'Business validation verified.';
    RAISE NOTICE 'Ownership validation verified.';
    RAISE NOTICE 'Database consistency verified.';
    RAISE NOTICE '========================================';

END;
$$;

ROLLBACK;