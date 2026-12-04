-- ============================================================
-- Commit 02: Create Review Function Tests
-- ============================================================

BEGIN;

DO $$
DECLARE
    v_member_id INTEGER;
    v_product_id INTEGER;
    v_review_id INTEGER;
    v_unpurchased_product INTEGER;
BEGIN

    -- Find an eligible member-product combination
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

    -- Test 01: Valid review
    v_review_id := public.create_review(
        v_member_id,
        v_product_id,
        5,
        'Excellent product. Highly recommended!'
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.review
        WHERE id = v_review_id
          AND member_id = v_member_id
          AND product_id = v_product_id
          AND rating = 5
    ) THEN
        RAISE EXCEPTION 'Test 01 FAILED: Review not saved correctly.';
    END IF;

    RAISE NOTICE 'Test 01 PASSED: Valid review created.';

    -- Test 02: Invalid rating
    BEGIN
        PERFORM public.create_review(
            v_member_id, v_product_id, 6, 'Invalid rating'
        );

        RAISE EXCEPTION 'Test 02 FAILED';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM <> 'Rating must be between 1 and 5.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 02 PASSED: Invalid rating rejected.';
    END;

    -- Test 03: Empty review content
    BEGIN
        PERFORM public.create_review(
            v_member_id, v_product_id, 5, '   '
        );

        RAISE EXCEPTION 'Test 03 FAILED';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM <> 'Review content cannot be empty.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 03 PASSED: Empty content rejected.';
    END;

    -- Test 04: Duplicate review
    BEGIN
        PERFORM public.create_review(
            v_member_id, v_product_id, 4, 'Duplicate review'
        );

        RAISE EXCEPTION 'Test 04 FAILED';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM <> 'You have already reviewed this product.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 04 PASSED: Duplicate review rejected.';
    END;

    -- Test 05: Non-existent member
    BEGIN
        PERFORM public.create_review(
            NULL, v_product_id, 5, 'Invalid member'
        );

        RAISE EXCEPTION 'Test 05 FAILED';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM <> 'Member does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 05 PASSED: Invalid member rejected.';
    END;

    -- Test 06: Non-existent product
    BEGIN
        PERFORM public.create_review(
            v_member_id, NULL, 5, 'Invalid product'
        );

        RAISE EXCEPTION 'Test 06 FAILED';
    EXCEPTION
        WHEN raise_exception THEN
            IF SQLERRM <> 'Product does not exist.' THEN
                RAISE;
            END IF;

            RAISE NOTICE 'Test 06 PASSED: Invalid product rejected.';
    END;

    -- Find a product without a completed purchase
    SELECT p.id
    INTO v_unpurchased_product
    FROM public.product AS p
    WHERE NOT EXISTS (
        SELECT 1
        FROM public.sale_order AS so
        JOIN public.sale_order_item AS soi
            ON so.id = soi.sale_order_id
        WHERE so.member_id = v_member_id
          AND soi.product_id = p.id
          AND so.status = 'COMPLETED'
    )
    LIMIT 1;

    -- Test 07: Purchase eligibility
    IF v_unpurchased_product IS NOT NULL THEN
        BEGIN
            PERFORM public.create_review(
                v_member_id,
                v_unpurchased_product,
                5,
                'Ineligible purchase'
            );

            RAISE EXCEPTION 'Test 07 FAILED';
        EXCEPTION
            WHEN raise_exception THEN
                IF SQLERRM <>
                    'Only products from completed orders can be reviewed.'
                THEN
                    RAISE;
                END IF;

                RAISE NOTICE 'Test 07 PASSED: Ineligible purchase rejected.';
        END;
    ELSE
        RAISE NOTICE 'Test 07 SKIPPED: No suitable test data.';
    END IF;

    RAISE NOTICE 'All executed create_review tests passed.';

END;
$$;

ROLLBACK;