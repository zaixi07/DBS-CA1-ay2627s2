-- ============================================================
-- Commit 11: Create Comment Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_review_id INTEGER;
    v_other_review_id INTEGER;

    v_author_id INTEGER;
    v_member_id INTEGER;

    v_comment_id INTEGER;
    v_reply_id INTEGER;
    v_nested_id INTEGER;
    v_other_comment_id INTEGER;

    v_invalid_member_id INTEGER;
    v_invalid_review_id INTEGER;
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


    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_member_id
    FROM public.member;

    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_review_id
    FROM public.review;

    SELECT COUNT(*)
    INTO v_count_before
    FROM public.comment;


    -- ========================================================
    -- TEST 01: Create valid top-level comment
    -- ========================================================

    v_comment_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Test top-level comment.'
    );

    IF v_comment_id IS NULL THEN
        RAISE EXCEPTION 'TEST 01 FAILED';
    END IF;

    RAISE NOTICE 'TEST 01 PASSED: Top-level comment';


    -- ========================================================
    -- TEST 02: Verify stored comment data
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_comment_id
          AND review_id = v_review_id
          AND member_id = v_member_id
          AND parent_comment_id IS NULL
          AND content = 'Test top-level comment.'
    ) THEN
        RAISE EXCEPTION 'TEST 02 FAILED';
    END IF;

    RAISE NOTICE 'TEST 02 PASSED: Stored comment data';


    -- ========================================================
    -- TEST 03: Review author replies to another member
    -- ========================================================

    v_reply_id := public.create_comment(
        v_author_id,
        v_review_id,
        'Thank you for your comment.',
        v_comment_id
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_reply_id
          AND member_id = v_author_id
          AND review_id = v_review_id
          AND parent_comment_id = v_comment_id
    ) THEN
        RAISE EXCEPTION 'TEST 03 FAILED';
    END IF;

    RAISE NOTICE 'TEST 03 PASSED: Review author reply';


    -- ========================================================
    -- TEST 04: Create nested reply
    -- ========================================================

    v_nested_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Nested reply test.',
        v_reply_id
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.comment
        WHERE id = v_nested_id
          AND review_id = v_review_id
          AND parent_comment_id = v_reply_id
    ) THEN
        RAISE EXCEPTION 'TEST 04 FAILED';
    END IF;

    RAISE NOTICE 'TEST 04 PASSED: Nested reply';


    -- ========================================================
    -- TEST 05: Reject author top-level comment
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_author_id,
            v_review_id,
            'Invalid author comment.'
        );

        RAISE EXCEPTION 'TEST 05 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <>
            'You cannot comment directly on your own review.'
        THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 05 PASSED: Author restriction';


    -- ========================================================
    -- TEST 06: Reject invalid member
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_invalid_member_id,
            v_review_id,
            'Invalid member.'
        );

        RAISE EXCEPTION 'TEST 06 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Member does not exist.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 06 PASSED: Invalid member';


    -- ========================================================
    -- TEST 07: Reject invalid review
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_member_id,
            v_invalid_review_id,
            'Invalid review.'
        );

        RAISE EXCEPTION 'TEST 07 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Review does not exist.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 07 PASSED: Invalid review';


    -- ========================================================
    -- TEST 08: Reject NULL content
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            NULL
        );

        RAISE EXCEPTION 'TEST 08 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Comment content cannot be empty.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 08 PASSED: NULL content';


    -- ========================================================
    -- TEST 09: Reject empty content
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            ''
        );

        RAISE EXCEPTION 'TEST 09 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Comment content cannot be empty.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 09 PASSED: Empty content';


    -- ========================================================
    -- TEST 10: Reject whitespace-only content
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            E'   \t\n   '
        );

        RAISE EXCEPTION 'TEST 10 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Comment content cannot be empty.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 10 PASSED: Whitespace content';


    -- ========================================================
    -- TEST 11: Reject nonexistent parent comment
    -- ========================================================

    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_comment_id
    FROM public.comment;

    BEGIN
        PERFORM public.create_comment(
            v_member_id,
            v_review_id,
            'Invalid parent.',
            v_invalid_comment_id
        );

        RAISE EXCEPTION 'TEST 11 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Parent comment does not exist.' THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 11 PASSED: Invalid parent comment';


    -- ========================================================
    -- TEST 12: Reject parent from another review
    -- ========================================================

    SELECT id
    INTO v_other_review_id
    FROM public.review
    WHERE id <> v_review_id
    ORDER BY id
    LIMIT 1;

    IF v_other_review_id IS NOT NULL THEN

        -- Temporary fixture for cross-review validation
        INSERT INTO public.comment (
            review_id,
            member_id,
            parent_comment_id,
            content
        )
        VALUES (
            v_other_review_id,
            v_member_id,
            NULL,
            'Cross-review test fixture.'
        )
        RETURNING id INTO v_other_comment_id;

        BEGIN
            PERFORM public.create_comment(
                v_member_id,
                v_review_id,
                'Cross-review reply.',
                v_other_comment_id
            );

            RAISE EXCEPTION 'TEST 12 FAILED';

        EXCEPTION WHEN raise_exception THEN
            IF SQLERRM <>
                'Parent comment must belong to the same review.'
            THEN
                RAISE;
            END IF;
        END;

        DELETE FROM public.comment
        WHERE id = v_other_comment_id;

        RAISE NOTICE 'TEST 12 PASSED: Cross-review restriction';

    ELSE
        RAISE NOTICE 'TEST 12 SKIPPED: Second review required';
    END IF;


    -- ========================================================
    -- TEST 13: Reject review author replying to own comment
    -- ========================================================

    BEGIN
        PERFORM public.create_comment(
            v_author_id,
            v_review_id,
            'Reply to own comment.',
            v_reply_id
        );

        RAISE EXCEPTION 'TEST 13 FAILED';

    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <>
            'Review authors can only reply to comments from other members.'
        THEN
            RAISE;
        END IF;
    END;

    RAISE NOTICE 'TEST 13 PASSED: Author reply restriction';


    -- ========================================================
    -- TEST 14: Verify final database consistency
    -- ========================================================

    SELECT COUNT(*)
    INTO v_count_after
    FROM public.comment;

    IF v_count_after <> v_count_before + 3 THEN
        RAISE EXCEPTION
            'TEST 14 FAILED: Unexpected comment count.';
    END IF;

    RAISE NOTICE 'TEST 14 PASSED: Database consistency';


    RAISE NOTICE '========================================';
    RAISE NOTICE 'ALL EXECUTED CREATE COMMENT TESTS PASSED';
    RAISE NOTICE '========================================';

END;
$$;

ROLLBACK;