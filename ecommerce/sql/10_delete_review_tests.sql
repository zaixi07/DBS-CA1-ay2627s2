-- ============================================================
-- Commit 05: Delete Review Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_member_id INTEGER;
    v_product_id INTEGER;
    v_review_id INTEGER;

    v_other_member_id INTEGER;
    v_other_product_id INTEGER;
    v_other_review_id INTEGER;

    v_parent_comment_id INTEGER;
    v_child_comment_id INTEGER;
    v_nested_comment_id INTEGER;

    v_deleted_id INTEGER;
    v_review_count_before BIGINT;
    v_comment_count_before BIGINT;

BEGIN

    -- ========================================================
    -- Prepare eligible test data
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


    -- Create target review
    v_review_id := public.create_review(
        v_member_id,
        v_product_id,
        5,
        'Temporary review for deletion testing.'
    );


    -- Find another eligible member-product combination
    SELECT so.member_id, soi.product_id
    INTO v_other_member_id, v_other_product_id
    FROM public.sale_order AS so
    JOIN public.sale_order_item AS soi
        ON so.id = soi.sale_order_id
    WHERE so.status = 'COMPLETED'
      AND so.member_id <> v_member_id
      AND NOT EXISTS (
          SELECT 1
          FROM public.review AS r
          WHERE r.member_id = so.member_id
            AND r.product_id = soi.product_id
      )
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'No second eligible member found for testing.';
    END IF;


    -- Create unrelated review
    v_other_review_id := public.create_review(
        v_other_member_id,
        v_other_product_id,
        4,
        'Unrelated review that must be preserved.'
    );


    -- ========================================================
    -- Prepare hierarchical comments
    -- ========================================================

    -- Top-level comment
    INSERT INTO public.comment (
        review_id,
        member_id,
        parent_comment_id,
        content
    )
    VALUES (
        v_review_id,
        v_other_member_id,
        NULL,
        'Temporary parent comment.'
    )
    RETURNING id INTO v_parent_comment_id;


    -- First-level reply
    INSERT INTO public.comment (
        review_id,
        member_id,
        parent_comment_id,
        content
    )
    VALUES (
        v_review_id,
        v_member_id,
        v_parent_comment_id,
        'Temporary reply.'
    )
    RETURNING id INTO v_child_comment_id;


    -- Nested reply
    INSERT INTO public.comment (
        review_id,
        member_id,
        parent_comment_id,
        content
    )
    VALUES (
        v_review_id,
        v_other_member_id,
        v_child_comment_id,
        'Temporary nested reply.'
    )
    RETURNING id INTO v_nested_comment_id;


    -- Record initial row counts
    SELECT COUNT(*)
    INTO v_review_count_before
    FROM public.review;

    SELECT COUNT(*)
    INTO v_comment_count_before
    FROM public.comment;


    -- ========================================================
    -- Test 01: Invalid member
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            NULL,
            v_review_id
        );

        RAISE EXCEPTION 'Test 01 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Member does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'Test 01 PASSED: Invalid member rejected.';

    END;


    -- ========================================================
    -- Test 02: Invalid review
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            v_member_id,
            NULL
        );

        RAISE EXCEPTION 'Test 02 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'Test 02 PASSED: Invalid review rejected.';

    END;


    -- ========================================================
    -- Test 03: Unauthorized deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            v_other_member_id,
            v_review_id
        );

        RAISE EXCEPTION 'Test 03 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <>
                'You can only delete your own reviews.'
            THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'Test 03 PASSED: Unauthorized deletion rejected.';

    END;


    -- ========================================================
    -- Test 04: Preserve data after failed deletion
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
    ) THEN
        RAISE EXCEPTION
            'Test 04 FAILED: Review was incorrectly deleted.';
    END IF;

    IF (
        SELECT COUNT(*)
        FROM public.comment
        WHERE review_id = v_review_id
    ) <> 3 THEN
        RAISE EXCEPTION
            'Test 04 FAILED: Comments were incorrectly deleted.';
    END IF;

    RAISE NOTICE
        'Test 04 PASSED: Failed deletion preserved data.';


    -- ========================================================
    -- Test 05: Successful deletion
    -- ========================================================

    v_deleted_id := public.delete_review(
        v_member_id,
        v_review_id
    );

    IF v_deleted_id IS DISTINCT FROM v_review_id THEN
        RAISE EXCEPTION
            'Test 05 FAILED: Incorrect deleted review ID.';
    END IF;

    RAISE NOTICE
        'Test 05 PASSED: Review deleted successfully.';


    -- ========================================================
    -- Test 06: Verify review removal
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
    ) THEN
        RAISE EXCEPTION
            'Test 06 FAILED: Review still exists.';
    END IF;

    RAISE NOTICE
        'Test 06 PASSED: Review removed from database.';


    -- ========================================================
    -- Test 07: Verify top-level comment removal
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_parent_comment_id
    ) THEN
        RAISE EXCEPTION
            'Test 07 FAILED: Parent comment still exists.';
    END IF;

    RAISE NOTICE
        'Test 07 PASSED: Parent comment removed.';


    -- ========================================================
    -- Test 08: Verify reply removal
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_child_comment_id
    ) THEN
        RAISE EXCEPTION
            'Test 08 FAILED: Child comment still exists.';
    END IF;

    RAISE NOTICE
        'Test 08 PASSED: Child comment removed.';


    -- ========================================================
    -- Test 09: Verify nested reply removal
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_nested_comment_id
    ) THEN
        RAISE EXCEPTION
            'Test 09 FAILED: Nested comment still exists.';
    END IF;

    RAISE NOTICE
        'Test 09 PASSED: Nested comment removed.';


    -- ========================================================
    -- Test 10: Preserve unrelated review
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_other_review_id
          AND member_id = v_other_member_id
          AND product_id = v_other_product_id
          AND rating = 4
          AND content =
              'Unrelated review that must be preserved.'
    ) THEN
        RAISE EXCEPTION
            'Test 10 FAILED: Unrelated review affected.';
    END IF;

    RAISE NOTICE
        'Test 10 PASSED: Unrelated review preserved.';


    -- ========================================================
    -- Test 11: Repeated deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            v_member_id,
            v_review_id
        );

        RAISE EXCEPTION 'Test 11 FAILED';

    EXCEPTION
        WHEN raise_exception THEN

            IF SQLERRM <> 'Review does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE
                'Test 11 PASSED: Repeated deletion rejected.';

    END;


    -- ========================================================
    -- Test 12: Final data integrity
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM public.review
    ) <> v_review_count_before - 1 THEN

        RAISE EXCEPTION
            'Test 12 FAILED: Incorrect review count.';

    END IF;


    IF (
        SELECT COUNT(*)
        FROM public.comment
    ) <> v_comment_count_before - 3 THEN

        RAISE EXCEPTION
            'Test 12 FAILED: Incorrect comment count.';

    END IF;


    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE review_id = v_review_id
    ) THEN

        RAISE EXCEPTION
            'Test 12 FAILED: Orphan comments detected.';

    END IF;


    RAISE NOTICE
        'Test 12 PASSED: Final data integrity verified.';


    RAISE NOTICE
        'All delete_review tests passed.';

END;
$$;

ROLLBACK;