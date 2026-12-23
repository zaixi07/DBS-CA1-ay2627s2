-- ============================================================
-- Commit 14: Comment Integration Tests
-- Purpose: Verify the complete comment lifecycle and
--          integration with review database functions
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_author_id INTEGER;
    v_member_id INTEGER;

    v_product_id INTEGER;
    v_other_product_id INTEGER;

    v_review_id INTEGER;
    v_other_review_id INTEGER;

    v_root_id INTEGER;
    v_reply_id INTEGER;
    v_nested_id INTEGER;
    v_deep_id INTEGER;
    v_second_root_id INTEGER;
    v_other_comment_id INTEGER;

    v_new_comment_id INTEGER;
    v_result_id INTEGER;

    v_review_count_before BIGINT;
    v_comment_count_before BIGINT;

    v_actual_order INTEGER[];
    v_expected_order INTEGER[];

BEGIN

    -- ========================================================
    -- Prepare test data
    -- ========================================================

    SELECT COUNT(*)
    INTO v_review_count_before
    FROM public.review;

    SELECT COUNT(*)
    INTO v_comment_count_before
    FROM public.comment;


    -- Find a completed purchase without an existing review
    SELECT so.member_id, soi.product_id
    INTO v_author_id, v_product_id

    FROM public.sale_order AS so

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    WHERE so.status = 'COMPLETED'

      AND NOT EXISTS (
          SELECT 1
          FROM public.review AS r
          WHERE r.member_id = so.member_id
            AND r.product_id = soi.product_id
      )

    ORDER BY so.member_id, soi.product_id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Test requires an unreviewed completed purchase.';
    END IF;


    -- Find another eligible member and product
    SELECT so.member_id, soi.product_id
    INTO v_member_id, v_other_product_id

    FROM public.sale_order AS so

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    WHERE so.status = 'COMPLETED'
      AND so.member_id <> v_author_id

      AND NOT EXISTS (
          SELECT 1
          FROM public.review AS r
          WHERE r.member_id = so.member_id
            AND r.product_id = soi.product_id
      )

    ORDER BY so.member_id, soi.product_id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Test requires a second eligible member.';
    END IF;


    -- ========================================================
    -- TEST 01: Create temporary reviews
    -- ========================================================

    v_review_id := public.create_review(
        v_author_id,
        v_product_id,
        5,
        'Integration test review.'
    );

    v_other_review_id := public.create_review(
        v_member_id,
        v_other_product_id,
        4,
        'Unrelated integration test review.'
    );

    IF v_review_id IS NULL
       OR v_other_review_id IS NULL
       OR v_review_id = v_other_review_id
    THEN
        RAISE EXCEPTION 'TEST 01 FAILED';
    END IF;

    RAISE NOTICE 'TEST 01 PASSED: Review creation';


    -- ========================================================
    -- TEST 02: Create top-level comment
    -- ========================================================

    v_root_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Is this product reliable?'
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_root_id
          AND review_id = v_review_id
          AND member_id = v_member_id
          AND parent_comment_id IS NULL
    ) THEN
        RAISE EXCEPTION 'TEST 02 FAILED';
    END IF;

    RAISE NOTICE 'TEST 02 PASSED: Top-level comment';


    -- ========================================================
    -- TEST 03: Review author replies
    -- ========================================================

    v_reply_id := public.create_comment(
        v_author_id,
        v_review_id,
        'Yes, it works very well.',
        v_root_id
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_reply_id
          AND member_id = v_author_id
          AND parent_comment_id = v_root_id
    ) THEN
        RAISE EXCEPTION 'TEST 03 FAILED';
    END IF;

    RAISE NOTICE 'TEST 03 PASSED: Review author reply';


    -- ========================================================
    -- TEST 04: Create multi-level replies
    -- ========================================================

    v_nested_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Thank you for the information.',
        v_reply_id
    );

    v_deep_id := public.create_comment(
        v_author_id,
        v_review_id,
        'You are welcome.',
        v_nested_id
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_deep_id
          AND depth = 3
          AND comment_path = ARRAY[
              v_root_id,
              v_reply_id,
              v_nested_id,
              v_deep_id
          ]
    ) THEN
        RAISE EXCEPTION 'TEST 04 FAILED';
    END IF;

    RAISE NOTICE 'TEST 04 PASSED: Multi-level replies';


    -- ========================================================
    -- TEST 05: Create independent comment branches
    -- ========================================================

    v_second_root_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Another top-level comment.'
    );

    v_other_comment_id := public.create_comment(
        v_author_id,
        v_other_review_id,
        'Comment belonging to another review.'
    );

    IF (
        SELECT COUNT(*)
        FROM public.get_comments(v_review_id)
    ) <> 5 THEN
        RAISE EXCEPTION 'TEST 05 FAILED';
    END IF;

    RAISE NOTICE 'TEST 05 PASSED: Independent branches';


    -- ========================================================
    -- TEST 06: Verify recursive ordering
    -- ========================================================

    v_expected_order := ARRAY[
        v_root_id,
        v_reply_id,
        v_nested_id,
        v_deep_id,
        v_second_root_id
    ];

    SELECT ARRAY_AGG(g.comment_id ORDER BY g.ordinality)
    INTO v_actual_order

    FROM public.get_comments(v_review_id)
         WITH ORDINALITY AS g;

    IF v_actual_order IS DISTINCT FROM v_expected_order THEN
        RAISE EXCEPTION 'TEST 06 FAILED';
    END IF;

    RAISE NOTICE 'TEST 06 PASSED: Recursive ordering';


    -- ========================================================
    -- TEST 07: Verify review isolation
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE review_id <> v_review_id
           OR comment_id = v_other_comment_id
    ) THEN
        RAISE EXCEPTION 'TEST 07 FAILED';
    END IF;

    RAISE NOTICE 'TEST 07 PASSED: Review isolation';


    -- ========================================================
    -- TEST 08: Reject author top-level comment
    -- ========================================================

    BEGIN

        PERFORM public.create_comment(
            v_author_id,
            v_review_id,
            'Invalid author comment.'
        );

        RAISE EXCEPTION 'TEST 08 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <>
            'You cannot comment directly on your own review.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 08 PASSED: Author restriction';


    -- ========================================================
    -- TEST 09: Reject cross-review replies
    -- ========================================================

    BEGIN

        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            'Invalid cross-review reply.',
            v_other_comment_id
        );

        RAISE EXCEPTION 'TEST 09 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <>
            'Parent comment must belong to the same review.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 09 PASSED: Cross-review restriction';


    -- ========================================================
    -- TEST 10: Reject unauthorized comment deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_comment(
            v_author_id,
            v_root_id
        );

        RAISE EXCEPTION 'TEST 10 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <>
            'You can only delete your own comments.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 10 PASSED: Ownership validation';


    -- ========================================================
    -- TEST 11: Verify rejected operations changed nothing
    -- ========================================================

    IF (
        SELECT COUNT(*)
        FROM public.get_comments(v_review_id)
    ) <> 5 THEN
        RAISE EXCEPTION 'TEST 11 FAILED';
    END IF;

    RAISE NOTICE 'TEST 11 PASSED: Failed operation isolation';


    -- ========================================================
    -- TEST 12: Delete middle-level comment
    -- ========================================================

    v_result_id := public.delete_comment(
        v_author_id,
        v_reply_id
    );

    IF v_result_id IS DISTINCT FROM v_reply_id
       OR EXISTS (
           SELECT 1
           FROM public.comment
           WHERE id = v_reply_id
       )
    THEN
        RAISE EXCEPTION 'TEST 12 FAILED';
    END IF;

    RAISE NOTICE 'TEST 12 PASSED: Middle-level deletion';


    -- ========================================================
    -- TEST 13: Verify hierarchy after reparenting
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_nested_id
          AND parent_comment_id = v_root_id
          AND depth = 1
    ) OR NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_deep_id
          AND parent_comment_id = v_nested_id
          AND depth = 2
    ) THEN
        RAISE EXCEPTION 'TEST 13 FAILED';
    END IF;

    RAISE NOTICE 'TEST 13 PASSED: Hierarchy preservation';


    -- ========================================================
    -- TEST 14: Delete root comment
    -- ========================================================

    v_result_id := public.delete_comment(
        v_member_id,
        v_root_id
    );

    IF v_result_id IS DISTINCT FROM v_root_id
       OR EXISTS (
           SELECT 1
           FROM public.comment
           WHERE id = v_root_id
       )
    THEN
        RAISE EXCEPTION 'TEST 14 FAILED';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_nested_id
          AND parent_comment_id IS NULL
          AND depth = 0
    ) THEN
        RAISE EXCEPTION 'TEST 14 FAILED: Root promotion';
    END IF;

    RAISE NOTICE 'TEST 14 PASSED: Root deletion and promotion';


    -- ========================================================
    -- TEST 15: Create reply after hierarchy modification
    -- ========================================================

    v_new_comment_id := public.create_comment(
        v_author_id,
        v_review_id,
        'Reply after hierarchy modification.',
        v_nested_id
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_new_comment_id
          AND parent_comment_id = v_nested_id
          AND depth = 1
    ) THEN
        RAISE EXCEPTION 'TEST 15 FAILED';
    END IF;

    RAISE NOTICE 'TEST 15 PASSED: Reply after reparenting';


    -- ========================================================
    -- TEST 16: Reject reply to deleted comment
    -- ========================================================

    BEGIN

        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            'Reply to deleted comment.',
            v_root_id
        );

        RAISE EXCEPTION 'TEST 16 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Parent comment does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 16 PASSED: Deleted parent validation';


    -- ========================================================
    -- TEST 17: Reject unauthorized review deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_review(
            v_member_id,
            v_review_id
        );

        RAISE EXCEPTION 'TEST 17 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <>
            'You can only delete your own reviews.'
        THEN
            RAISE;
        END IF;

    END;

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
    ) OR (
        SELECT COUNT(*)
        FROM public.get_comments(v_review_id)
    ) <> 4 THEN
        RAISE EXCEPTION 'TEST 17 FAILED: Data preservation';
    END IF;

    RAISE NOTICE 'TEST 17 PASSED: Review ownership validation';


    -- ========================================================
    -- TEST 18: Delete review and cascade comments
    -- ========================================================

    v_result_id := public.delete_review(
        v_author_id,
        v_review_id
    );

    IF v_result_id IS DISTINCT FROM v_review_id THEN
        RAISE EXCEPTION 'TEST 18 FAILED';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
    ) OR EXISTS (
        SELECT 1
        FROM public.comment
        WHERE review_id = v_review_id
    ) THEN
        RAISE EXCEPTION 'TEST 18 FAILED: Cascade deletion';
    END IF;

    RAISE NOTICE 'TEST 18 PASSED: Review cascade deletion';


    -- ========================================================
    -- TEST 19: Verify unrelated review remains unchanged
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_other_review_id
          AND member_id = v_member_id
    ) OR NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_other_comment_id
          AND review_id = v_other_review_id
          AND member_id = v_author_id
          AND content = 'Comment belonging to another review.'
    ) THEN
        RAISE EXCEPTION 'TEST 19 FAILED';
    END IF;

    RAISE NOTICE 'TEST 19 PASSED: Unrelated data preservation';


    -- ========================================================
    -- TEST 20: Reject comments on deleted review
    -- ========================================================

    BEGIN

        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            'Comment on deleted review.'
        );

        RAISE EXCEPTION 'TEST 20 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Review does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 20 PASSED: Deleted review validation';


    -- ========================================================
    -- TEST 21: Verify no orphan comments
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment AS c

        LEFT JOIN public.review AS r
            ON c.review_id = r.id

        LEFT JOIN public.comment AS p
            ON c.parent_comment_id = p.id

        WHERE r.id IS NULL

           OR (
               c.parent_comment_id IS NOT NULL
               AND (
                   p.id IS NULL
                   OR p.review_id <> c.review_id
               )
           )
    ) THEN
        RAISE EXCEPTION 'TEST 21 FAILED';
    END IF;

    RAISE NOTICE 'TEST 21 PASSED: Referential integrity';


    -- ========================================================
    -- TEST 22: Final database consistency
    -- ========================================================

    PERFORM public.delete_review(
        v_member_id,
        v_other_review_id
    );

    IF (
        SELECT COUNT(*)
        FROM public.review
    ) <> v_review_count_before

    OR (
        SELECT COUNT(*)
        FROM public.comment
    ) <> v_comment_count_before

    THEN
        RAISE EXCEPTION 'TEST 22 FAILED';
    END IF;

    RAISE NOTICE 'TEST 22 PASSED: Final database consistency';


    RAISE NOTICE '========================================';
    RAISE NOTICE 'ALL 22 COMMENT INTEGRATION TESTS PASSED';
    RAISE NOTICE '========================================';

END;
$$;

ROLLBACK;