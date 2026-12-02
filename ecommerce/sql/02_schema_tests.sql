BEGIN;

DO $$
DECLARE
    v_member_id INTEGER := 2;
    v_product_id INTEGER := 1;
    v_other_member_id INTEGER;
    v_other_product_id INTEGER;

    v_review_id INTEGER;
    v_review2_id INTEGER;
    v_comment_id INTEGER;
    v_reply_id INTEGER;

BEGIN
    SELECT id INTO STRICT v_other_member_id
    FROM member
    WHERE id <> v_member_id
    LIMIT 1;

    SELECT id INTO STRICT v_other_product_id
    FROM product
    WHERE id <> v_product_id
    LIMIT 1;

    -- Test 1: Valid review
    INSERT INTO review (
        member_id, product_id, rating, content
    )
    VALUES (
        v_member_id, v_product_id, 5, 'Test review'
    )
    RETURNING id INTO v_review_id;

    RAISE NOTICE 'PASS 01: Valid review';

    -- Test 2: Invalid rating
    BEGIN
        INSERT INTO review (
            member_id, product_id, rating, content
        )
        VALUES (
            v_member_id, v_other_product_id, 6, 'Invalid rating'
        );

        RAISE EXCEPTION 'FAIL 02: Invalid rating accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 02: Rating constraint';
    END;

    -- Test 3: Duplicate review
    BEGIN
        INSERT INTO review (
            member_id, product_id, rating, content
        )
        VALUES (
            v_member_id, v_product_id, 4, 'Duplicate'
        );

        RAISE EXCEPTION 'FAIL 03: Duplicate accepted';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'PASS 03: Unique constraint';
    END;

    -- Test 4: Empty content
    BEGIN
        INSERT INTO review (
            member_id, product_id, rating, content
        )
        VALUES (
            v_member_id, v_other_product_id, 5, '   '
        );

        RAISE EXCEPTION 'FAIL 04: Empty content accepted';

    EXCEPTION
        WHEN check_violation THEN
            RAISE NOTICE 'PASS 04: Content constraint';
    END;

    -- Test 5: NOT NULL
    BEGIN
        INSERT INTO review (
            member_id, product_id, rating, content
        )
        VALUES (
            v_member_id, v_other_product_id, NULL, 'Test'
        );

        RAISE EXCEPTION 'FAIL 05: NULL rating accepted';

    EXCEPTION
        WHEN not_null_violation THEN
            RAISE NOTICE 'PASS 05: NOT NULL constraint';
    END;

    -- Test 6: Invalid foreign key
    BEGIN
        INSERT INTO review (
            member_id, product_id, rating, content
        )
        VALUES (
            -999999, v_product_id, 5, 'Invalid member'
        );

        RAISE EXCEPTION 'FAIL 06: Invalid member accepted';

    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE NOTICE 'PASS 06: Foreign key constraint';
    END;

    -- Test 7: Nested comments
    INSERT INTO comment (
        review_id, member_id, content
    )
    VALUES (
        v_review_id, v_other_member_id, 'Parent comment'
    )
    RETURNING id INTO v_comment_id;

    INSERT INTO comment (
        review_id, member_id,
        parent_comment_id, content
    )
    VALUES (
        v_review_id, v_member_id,
        v_comment_id, 'Nested reply'
    )
    RETURNING id INTO v_reply_id;

    INSERT INTO comment (
        review_id, member_id,
        parent_comment_id, content
    )
    VALUES (
        v_review_id, v_other_member_id,
        v_reply_id, 'Third-level reply'
    );

    RAISE NOTICE 'PASS 07: Nested comments';

    -- Test 8: Cross-review reply
    INSERT INTO review (
        member_id, product_id, rating, content
    )
    VALUES (
        v_member_id, v_other_product_id, 5, 'Second review'
    )
    RETURNING id INTO v_review2_id;

    BEGIN
        INSERT INTO comment (
            review_id, member_id,
            parent_comment_id, content
        )
        VALUES (
            v_review2_id, v_other_member_id,
            v_comment_id, 'Invalid reply'
        );

        RAISE EXCEPTION 'FAIL 08: Cross-review reply accepted';

    EXCEPTION
        WHEN foreign_key_violation THEN
            RAISE NOTICE 'PASS 08: Composite foreign key';
    END;

    -- Test 9: Soft deletion structure
    UPDATE comment
    SET deleted_at = NOW()
    WHERE id = v_comment_id;

    IF EXISTS (
        SELECT 1 FROM comment
        WHERE id = v_comment_id
        AND deleted_at IS NOT NULL
    ) AND EXISTS (
        SELECT 1 FROM comment
        WHERE id = v_reply_id
        AND parent_comment_id = v_comment_id
    ) THEN
        RAISE NOTICE 'PASS 09: Soft deletion preserves replies';
    ELSE
        RAISE EXCEPTION 'FAIL 09: Reply structure damaged';
    END IF;

    -- Test 10: Cascade deletion
    DELETE FROM review
    WHERE id = v_review_id;

    IF NOT EXISTS (
        SELECT 1 FROM comment
        WHERE review_id = v_review_id
    ) THEN
        RAISE NOTICE 'PASS 10: Cascade deletion';
    ELSE
        RAISE EXCEPTION 'FAIL 10: Orphan comments exist';
    END IF;

    RAISE NOTICE 'ALL 10 SCHEMA TESTS PASSED';

END;
$$;

ROLLBACK;