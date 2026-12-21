-- ============================================================
-- Commit 12: Get Comments Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_review_id INTEGER;
    v_other_review_id INTEGER;
    v_author_id INTEGER;
    v_member_id INTEGER;

    v_root_id INTEGER;
    v_reply_id INTEGER;
    v_nested_id INTEGER;
    v_deep_reply_id INTEGER;
    v_second_root_id INTEGER;
    v_other_comment_id INTEGER;

    v_invalid_review_id INTEGER;
    v_count_before BIGINT;
    v_count_after BIGINT;

    v_actual_order INTEGER[];
    v_expected_order INTEGER[];

    v_username TEXT;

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


    SELECT id, username
    INTO v_member_id, v_username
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
    FROM public.get_comments(v_review_id);


    -- Create hierarchical test fixtures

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

    v_deep_reply_id := public.create_comment(
        v_author_id,
        v_review_id,
        'Third-level reply.',
        v_nested_id
    );

    v_second_root_id := public.create_comment(
        v_member_id,
        v_review_id,
        'Second root comment.'
    );


    -- ========================================================
    -- TEST 01: Retrieve newly created comments
    -- ========================================================

    SELECT COUNT(*)
    INTO v_count_after
    FROM public.get_comments(v_review_id);

    IF v_count_after <> v_count_before + 5 THEN
        RAISE EXCEPTION 'TEST 01 FAILED';
    END IF;

    RAISE NOTICE 'TEST 01 PASSED: Comment retrieval';


    -- ========================================================
    -- TEST 02: Top-level comment depth
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_root_id
          AND depth = 0
          AND parent_comment_id IS NULL
    ) THEN
        RAISE EXCEPTION 'TEST 02 FAILED';
    END IF;

    RAISE NOTICE 'TEST 02 PASSED: Top-level depth';


    -- ========================================================
    -- TEST 03: First-level reply depth
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_reply_id
          AND depth = 1
          AND parent_comment_id = v_root_id
    ) THEN
        RAISE EXCEPTION 'TEST 03 FAILED';
    END IF;

    RAISE NOTICE 'TEST 03 PASSED: First-level depth';


    -- ========================================================
    -- TEST 04: Second-level reply depth
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_nested_id
          AND depth = 2
          AND parent_comment_id = v_reply_id
    ) THEN
        RAISE EXCEPTION 'TEST 04 FAILED';
    END IF;

    RAISE NOTICE 'TEST 04 PASSED: Second-level depth';


    -- ========================================================
    -- TEST 05: Deep nested reply
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_deep_reply_id
          AND depth = 3
          AND parent_comment_id = v_nested_id
    ) THEN
        RAISE EXCEPTION 'TEST 05 FAILED';
    END IF;

    RAISE NOTICE 'TEST 05 PASSED: Deep nested reply';


    -- ========================================================
    -- TEST 06: Root comment path
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_root_id
          AND comment_path = ARRAY[v_root_id]
    ) THEN
        RAISE EXCEPTION 'TEST 06 FAILED';
    END IF;

    RAISE NOTICE 'TEST 06 PASSED: Root comment path';


    -- ========================================================
    -- TEST 07: Nested comment path
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_deep_reply_id
          AND comment_path = ARRAY[
              v_root_id,
              v_reply_id,
              v_nested_id,
              v_deep_reply_id
          ]
    ) THEN
        RAISE EXCEPTION 'TEST 07 FAILED';
    END IF;

    RAISE NOTICE 'TEST 07 PASSED: Nested comment path';


    -- ========================================================
    -- TEST 08: Hierarchical ordering
    -- ========================================================

    v_expected_order := ARRAY[
        v_root_id,
        v_reply_id,
        v_nested_id,
        v_deep_reply_id,
        v_second_root_id
    ];

    SELECT ARRAY_AGG(g.comment_id ORDER BY g.ordinality)
    INTO v_actual_order

    FROM public.get_comments(v_review_id)
         WITH ORDINALITY AS g

    WHERE g.comment_id = ANY(v_expected_order);

    IF v_actual_order IS DISTINCT FROM v_expected_order THEN
        RAISE EXCEPTION 'TEST 08 FAILED';
    END IF;

    RAISE NOTICE 'TEST 08 PASSED: Hierarchical ordering';


    -- ========================================================
    -- TEST 09: Username join
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_root_id
          AND member_id = v_member_id
          AND username = v_username
    ) THEN
        RAISE EXCEPTION 'TEST 09 FAILED';
    END IF;

    RAISE NOTICE 'TEST 09 PASSED: Username join';


    -- ========================================================
    -- TEST 10: Comment content
    -- ========================================================

    IF NOT EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE comment_id = v_root_id
          AND content = 'Root comment.'
    ) THEN
        RAISE EXCEPTION 'TEST 10 FAILED';
    END IF;

    RAISE NOTICE 'TEST 10 PASSED: Comment content';


    -- ========================================================
    -- TEST 11: Review isolation
    -- ========================================================

    IF EXISTS (
        SELECT 1
        FROM public.get_comments(v_review_id)
        WHERE review_id <> v_review_id
    ) THEN
        RAISE EXCEPTION 'TEST 11 FAILED';
    END IF;

    RAISE NOTICE 'TEST 11 PASSED: Review isolation';


    -- ========================================================
    -- TEST 12: Cross-review isolation
    -- ========================================================

    SELECT id
    INTO v_other_review_id
    FROM public.review
    WHERE id <> v_review_id
    ORDER BY id
    LIMIT 1;

    IF v_other_review_id IS NOT NULL THEN

        -- Choose a member who is not the other review's author
        SELECT m.id
        INTO v_other_comment_id
        FROM public.member AS m
        JOIN public.review AS r
            ON r.id = v_other_review_id
        WHERE m.id <> r.member_id
        ORDER BY m.id
        LIMIT 1;

        v_other_comment_id := public.create_comment(
            v_other_comment_id,
            v_other_review_id,
            'Other review comment.'
        );

        IF EXISTS (
            SELECT 1
            FROM public.get_comments(v_review_id)
            WHERE comment_id = v_other_comment_id
        ) THEN
            RAISE EXCEPTION 'TEST 12 FAILED';
        END IF;

        RAISE NOTICE 'TEST 12 PASSED: Cross-review isolation';

    ELSE
        RAISE NOTICE 'TEST 12 SKIPPED: Second review required';
    END IF;


    -- ========================================================
    -- TEST 13: Invalid review ID
    -- ========================================================

    SELECT COALESCE(MAX(id), 0) + 1
    INTO v_invalid_review_id
    FROM public.review;

    BEGIN

        PERFORM public.get_comments(v_invalid_review_id);

        RAISE EXCEPTION 'TEST 13 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Review does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 13 PASSED: Invalid review ID';


    -- ========================================================
    -- TEST 14: NULL review ID
    -- ========================================================

    BEGIN

        PERFORM public.get_comments(NULL);

        RAISE EXCEPTION 'TEST 14 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Review does not exist.' THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE 'TEST 14 PASSED: NULL review ID';


    -- ========================================================
    -- TEST 15: Empty comment result
    -- ========================================================

    SELECT r.id
    INTO v_other_review_id
    FROM public.review AS r
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.comment AS c
        WHERE c.review_id = r.id
    )
    LIMIT 1;

    IF v_other_review_id IS NOT NULL THEN

        IF EXISTS (
            SELECT 1
            FROM public.get_comments(v_other_review_id)
        ) THEN
            RAISE EXCEPTION 'TEST 15 FAILED';
        END IF;

        RAISE NOTICE 'TEST 15 PASSED: Empty comment result';

    ELSE
        RAISE NOTICE 'TEST 15 SKIPPED: Empty review required';
    END IF;


    RAISE NOTICE '========================================';
    RAISE NOTICE 'ALL EXECUTED GET COMMENTS TESTS PASSED';
    RAISE NOTICE '========================================';

END;
$$;

ROLLBACK;