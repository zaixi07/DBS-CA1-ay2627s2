-- ============================================================
-- Commit 17: Sales Summary Tests
-- ============================================================

BEGIN;

DO $$
DECLARE

    v_dimension TEXT;

    v_expected_revenue NUMERIC;
    v_actual_revenue NUMERIC;

    v_expected_quantity BIGINT;
    v_actual_quantity BIGINT;

    v_expected_orders BIGINT;
    v_actual_orders BIGINT;

BEGIN

    -- Calculate independent baseline
    SELECT
        COALESCE(
            ROUND(
                SUM(
                    soi.quantity::NUMERIC * p.unit_price
                ),
                2
            ),
            0
        ),

        COALESCE(
            SUM(soi.quantity),
            0
        )::BIGINT,

        COUNT(DISTINCT so.id)

    INTO
        v_expected_revenue,
        v_expected_quantity,
        v_expected_orders

    FROM public.sale_order AS so

    JOIN public.member AS m
        ON m.id = so.member_id

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    JOIN public.product AS p
        ON p.id = soi.product_id

    WHERE so.status = 'COMPLETED';


    IF v_expected_orders = 0 THEN
        RAISE EXCEPTION
            'Test requires completed sales orders.';
    END IF;


    -- ========================================================
    -- TEST 01-06: Revenue and quantity consistency
    -- ========================================================

    FOREACH v_dimension IN ARRAY ARRAY[
        'product_type',
        'product',
        'gender',
        'age_group',
        'month',
        'member'
    ]

    LOOP

        SELECT
            COALESCE(SUM(s.total_revenue), 0),
            COALESCE(SUM(s.total_quantity), 0)::BIGINT

        INTO
            v_actual_revenue,
            v_actual_quantity

        FROM public.get_sale_order_summary(
            v_dimension
        ) AS s;


        IF ABS(
            v_actual_revenue - v_expected_revenue
        ) > 0.01 THEN

            RAISE EXCEPTION
                'Revenue mismatch for %',
                v_dimension;

        END IF;


        IF v_actual_quantity IS DISTINCT FROM
            v_expected_quantity
        THEN

            RAISE EXCEPTION
                'Quantity mismatch for %',
                v_dimension;

        END IF;


        RAISE NOTICE
            'PASSED: % revenue and quantity consistency',
            v_dimension;

    END LOOP;


    -- ========================================================
    -- TEST 07: Distinct order counting by member
    -- ========================================================

    SELECT
        COALESCE(SUM(s.total_orders), 0)::BIGINT

    INTO v_actual_orders

    FROM public.get_sale_order_summary(
        'member'
    ) AS s;


    IF v_actual_orders IS DISTINCT FROM
        v_expected_orders
    THEN

        RAISE EXCEPTION
            'TEST 07 FAILED: Order counting mismatch';

    END IF;

    RAISE NOTICE
        'TEST 07 PASSED: Distinct order counting';


    -- ========================================================
    -- TEST 08: Average order value
    -- ========================================================

    IF EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(
            'product_type'
        ) AS s

        WHERE s.average_order_value IS DISTINCT FROM

            ROUND(
                s.total_revenue
                /
                NULLIF(s.total_orders, 0),
                2
            )

    ) THEN

        RAISE EXCEPTION
            'TEST 08 FAILED: Average order value';

    END IF;

    RAISE NOTICE
        'TEST 08 PASSED: Average order value';


    -- ========================================================
    -- TEST 09: Invalid grouping dimension
    -- ========================================================

    BEGIN

        PERFORM public.get_sale_order_summary(
            'invalid_group'
        );

        RAISE EXCEPTION 'TEST 09 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Invalid grouping dimension.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE
        'TEST 09 PASSED: Invalid grouping rejected';


    -- ========================================================
    -- TEST 10: NULL grouping dimension
    -- ========================================================

    BEGIN

        PERFORM public.get_sale_order_summary(NULL);

        RAISE EXCEPTION 'TEST 10 FAILED';

    EXCEPTION WHEN raise_exception THEN

        IF SQLERRM <> 'Invalid grouping dimension.'
        THEN
            RAISE;
        END IF;

    END;

    RAISE NOTICE
        'TEST 10 PASSED: NULL grouping rejected';


    -- ========================================================
    -- TEST 11: Default grouping
    -- ========================================================

    IF EXISTS (

        SELECT *
        FROM public.get_sale_order_summary()

        EXCEPT

        SELECT *
        FROM public.get_sale_order_summary(
            'product_type'
        )

    ) OR EXISTS (

        SELECT *
        FROM public.get_sale_order_summary(
            'product_type'
        )

        EXCEPT

        SELECT *
        FROM public.get_sale_order_summary()

    ) THEN

        RAISE EXCEPTION
            'TEST 11 FAILED: Default grouping';

    END IF;

    RAISE NOTICE
        'TEST 11 PASSED: Default grouping';


    -- ========================================================
    -- TEST 12: Revenue descending order
    -- ========================================================

    IF EXISTS (

        SELECT 1

        FROM (

            SELECT
                s.total_revenue,

                LAG(s.total_revenue) OVER (
                    ORDER BY s.ordinality
                ) AS previous_revenue

            FROM public.get_sale_order_summary(
                'product_type'
            ) WITH ORDINALITY AS s

        ) AS ordered_data

        WHERE ordered_data.total_revenue
            > ordered_data.previous_revenue

    ) THEN

        RAISE EXCEPTION
            'TEST 12 FAILED: Revenue sorting';

    END IF;

    RAISE NOTICE
        'TEST 12 PASSED: Revenue sorting';


    RAISE NOTICE
        '========================================';

    RAISE NOTICE
        'ALL 12 SALES SUMMARY TESTS PASSED';

    RAISE NOTICE
        '========================================';

END;
$$;

ROLLBACK;