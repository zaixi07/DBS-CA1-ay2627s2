-- ============================================================
-- Commit 13: Delete Comment Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_review_id INTEGER;
    v_author_id INTEGER;
    v_member_id INTEGER;

    v_root_id INTEGER;
    v_reply_id INTEGER;
    v_nested_id INTEGER;
    v_deep_id INTEGER;
    v_unrelated_id INTEGER;
    v_deleted_id INTEGER;

    v_invalid_member_id INTEGER;
    v_invalid_comment_id INTEGER;

    v_count_before BIGINT;
    v_count_after BIGINT;

BEGIN

    -- ========================================================
    -- Prepare test data
    -- ========================================================

    SELECT id, member_id
    INTO v_review_id, v_author_id
    FROM public.review
    ORDER BY id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Test requires at least one existing review.';
    END IF;


    SELECT id
    INTO v_member_id
    FROM public.member
    WHERE id <> v_author_id
    ORDER BY id
    LIMIT 1;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Test requires at least two members.';
    END IF;


    SELECT COUNT(*)
    INTO v_count_before
    FROM public.comment;


    -- Create a four-level comment hierarchy

    v_root_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Root comment.'
    );

    v_reply_id := public.create_comment(
        v_author_id,
        v_review_id,
        'First-level reply.',
        v_root_id
    );

    v_nested_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Second-level reply.',
        v_reply_id
    );

    v_deep_id := public.create_comment(
        v_author_id,
        v_review_id,
        'Third-level reply.',
        v_nested_id
    );

    v_unrelated_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Unrelated root comment.'
    );


    -- ========================================================
    -- TEST 01: Reject invalid member
    -- ========================================================

    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_member_id
    FROM public.member;

    BEGIN

        PERFORM public.delete_comment(
            v_invalid_member_id,
            v_root_id
        );

        RAISE EXCEPTION 'TEST 01 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Member does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 01 PASSED: Invalid member';


    -- ========================================================
    -- TEST 02: Reject invalid comment
    -- ========================================================

    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_comment_id
    FROM public.comment;

    BEGIN

        PERFORM public.delete_comment(
            v_member_id,
            v_invalid_comment_id
        );

        RAISE EXCEPTION 'TEST 02 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Comment does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 02 PASSED: Invalid comment';


    -- ========================================================
    -- TEST 03: Reject unauthorized deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_comment(
            v_author_id,
            v_root_id
        );

        RAISE EXCEPTION 'TEST 03 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <>
            'You can only delete your own comments.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 03 PASSED: Ownership validation';


    -- ========================================================
    -- TEST 04: Verify unauthorized deletion changed nothing
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_root_id
          AND member_id = v_member_id
          AND parent_comment_id IS NULL
    ) OR NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_reply_id
          AND parent_comment_id = v_root_id
    ) THEN

        RAISE EXCEPTION 'TEST 04 FAILED';

    END IF;

    RAISE NOTICE 'TEST 04 PASSED: Unauthorized deletion isolation';


    -- ========================================================
    -- TEST 05: Delete a leaf comment
    -- ========================================================

    v_deleted_id := public.delete_comment(
        v_member_id,
        v_unrelated_id
    );

    IF v_deleted_id IS DISTINCT FROM v_unrelated_id
       OR EXISTS (
           SELECT 1
           FROM public.comment
           WHERE id = v_unrelated_id
       )
    THEN
        RAISE EXCEPTION 'TEST 05 FAILED';
    END IF;

    RAISE NOTICE 'TEST 05 PASSED: Leaf comment deletion';


    -- ========================================================
    -- TEST 06: Delete a middle-level comment
    -- ========================================================

    v_deleted_id := public.delete_comment(
        v_author_id,
        v_reply_id
    );

    IF v_deleted_id IS DISTINCT FROM v_reply_id THEN
        RAISE EXCEPTION 'TEST 06 FAILED';
    END IF;

    RAISE NOTICE 'TEST 06 PASSED: Middle-level deletion';


    -- ========================================================
    -- TEST 07: Verify deleted comment no longer exists
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_reply_id
    ) THEN
        RAISE EXCEPTION 'TEST 07 FAILED';
    END IF;

    RAISE NOTICE 'TEST 07 PASSED: Target removed';


    -- ========================================================
    -- TEST 08: Verify direct child is reparented
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_nested_id
          AND parent_comment_id = v_root_id
          AND member_id = v_member_id
    ) THEN
        RAISE EXCEPTION 'TEST 08 FAILED';
    END IF;

    RAISE NOTICE 'TEST 08 PASSED: Child reparenting';


    -- ========================================================
    -- TEST 09: Verify deeper descendants remain unchanged
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_deep_id
          AND parent_comment_id = v_nested_id
          AND member_id = v_author_id
          AND content = 'Third-level reply.'
    ) THEN
        RAISE EXCEPTION 'TEST 09 FAILED';
    END IF;

    RAISE NOTICE 'TEST 09 PASSED: Descendant preservation';


    -- ========================================================
    -- TEST 10: Delete top-level comment
    -- ========================================================

    v_deleted_id := public.delete_comment(
        v_member_id,
        v_root_id
    );

    IF v_deleted_id IS DISTINCT FROM v_root_id
       OR EXISTS (
           SELECT 1
           FROM public.comment
           WHERE id = v_root_id
       )
    THEN
        RAISE EXCEPTION 'TEST 10 FAILED';
    END IF;

    RAISE NOTICE 'TEST 10 PASSED: Root deletion';


    -- ========================================================
    -- TEST 11: Verify child promoted to top-level
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_nested_id
          AND parent_comment_id IS NULL
          AND review_id = v_review_id
    ) THEN
        RAISE EXCEPTION 'TEST 11 FAILED';
    END IF;

    RAISE NOTICE 'TEST 11 PASSED: Root promotion';


    -- ========================================================
    -- TEST 12: Verify recursive hierarchy after deletion
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_nested_id
          AND depth = 0
          AND comment_path = ARRAY[v_nested_id]
    ) OR NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_deep_id
          AND depth = 1
          AND parent_comment_id = v_nested_id
          AND comment_path = ARRAY[v_nested_id, v_deep_id]
    ) THEN

        RAISE EXCEPTION 'TEST 12 FAILED';

    END IF;

    RAISE NOTICE 'TEST 12 PASSED: Recursive hierarchy';


    -- ========================================================
    -- TEST 13: Reject repeated deletion
    -- ========================================================

    BEGIN

        PERFORM public.delete_comment(
            v_member_id,
            v_root_id
        );

        RAISE EXCEPTION 'TEST 13 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Comment does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 13 PASSED: Repeated deletion';


    -- ========================================================
    -- TEST 14: Verify no orphan comments
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.comment AS c
        LEFT JOIN public.comment AS p
            ON c.parent_comment_id = p.id
        WHERE c.review_id = v_review_id
          AND c.parent_comment_id IS NOT NULL
          AND (
              p.id IS NULL
              OR p.review_id <> c.review_id
          )
    ) THEN
        RAISE EXCEPTION 'TEST 14 FAILED';
    END IF;

    RAISE NOTICE 'TEST 14 PASSED: Referential integrity';


    -- ========================================================
    -- TEST 15: Verify final database consistency
    -- ========================================================

    SELECT COUNT(*)
    INTO v_count_after
    FROM public.comment;

    -- Five created, three deleted, two remaining
    IF v_count_after <> v_count_before + 2 THEN
        RAISE EXCEPTION 'TEST 15 FAILED';
    END IF;

    RAISE NOTICE 'TEST 15 PASSED: Database consistency';


    RAISE NOTICE '========================================';
    RAISE NOTICE 'ALL DELETE COMMENT TESTS PASSED';
    RAISE NOTICE '========================================';

END;
$$;

ROLLBACK;