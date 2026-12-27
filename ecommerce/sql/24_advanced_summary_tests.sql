-- ============================================================
-- Commit 18: Advanced Dashboard Integration Tests
-- ============================================================

BEGIN;

DO $$
DECLARE

    v_expected NUMERIC;
    v_actual NUMERIC;

    v_expected_orders BIGINT;
    v_actual_orders BIGINT;

    v_gender TEXT;
    v_product_type TEXT;
    v_age_group TEXT;

    v_start_date DATE;
    v_end_date DATE;

    v_status TEXT;
    v_sort_field TEXT;
    v_direction TEXT;

    v_test RECORD;

BEGIN

    -- ========================================================
    -- Prepare existing database fixtures
    -- ========================================================

    SELECT

        m.gender::TEXT,
        p.product_type::TEXT,
        so.order_datetime::DATE

    INTO

        v_gender,
        v_product_type,
        v_start_date

    FROM public.sale_order AS so

    JOIN public.member AS m
        ON m.id = so.member_id

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    JOIN public.product AS p
        ON p.id = soi.product_id

    WHERE so.status = 'COMPLETED'
      AND m.gender IS NOT NULL
      AND p.product_type IS NOT NULL

    ORDER BY so.id

    LIMIT 1;


    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Test requires valid completed sales data.';

    END IF;


    v_end_date := v_start_date;


    -- ========================================================
    -- TEST 01: Default Revenue
    -- ========================================================

    SELECT COALESCE(
        ROUND(
            SUM(soi.quantity::NUMERIC * p.unit_price),
            2
        ),
        0
    )

    INTO v_expected

    FROM public.sale_order AS so

    JOIN public.member AS m
        ON m.id = so.member_id

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    JOIN public.product AS p
        ON p.id = soi.product_id

    WHERE so.status = 'COMPLETED';


    SELECT k.total_revenue

    INTO v_actual

    FROM public.get_sale_order_kpi() AS k;


    IF v_actual IS DISTINCT FROM v_expected THEN

        RAISE EXCEPTION
            'TEST 01 FAILED: Default revenue';

    END IF;

    RAISE NOTICE 'TEST 01 PASSED: Default revenue';


    -- ========================================================
    -- TEST 02: Inclusive Date Range
    -- ========================================================

    SELECT COUNT(DISTINCT so.id)

    INTO v_expected_orders

    FROM public.sale_order AS so

    JOIN public.member AS m
        ON m.id = so.member_id

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    JOIN public.product AS p
        ON p.id = soi.product_id

    WHERE so.status = 'COMPLETED'

      AND so.order_datetime::DATE
          BETWEEN v_start_date AND v_end_date;


    SELECT k.total_orders

    INTO v_actual_orders

    FROM public.get_sale_order_kpi(

        p_start_date => v_start_date,
        p_end_date => v_end_date

    ) AS k;


    IF v_actual_orders IS DISTINCT FROM
        v_expected_orders
    THEN

        RAISE EXCEPTION
            'TEST 02 FAILED: Inclusive date range';

    END IF;

    RAISE NOTICE 'TEST 02 PASSED: Inclusive date range';


    -- ========================================================
    -- TEST 03: Gender Filter
    -- ========================================================

    IF NOT EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'gender',
            p_gender => v_gender

        )

    ) OR EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'gender',
            p_gender => v_gender

        ) AS s

        WHERE UPPER(s.group_name)
            <> UPPER(v_gender)

    ) THEN

        RAISE EXCEPTION
            'TEST 03 FAILED: Gender filter';

    END IF;

    RAISE NOTICE 'TEST 03 PASSED: Gender filter';


    -- ========================================================
    -- TEST 04: Product Type Filter
    -- ========================================================

    IF NOT EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'product_type',
            p_product_type => v_product_type

        )

    ) OR EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'product_type',
            p_product_type => v_product_type

        ) AS s

        WHERE LOWER(s.group_name)
            <> LOWER(v_product_type)

    ) THEN

        RAISE EXCEPTION
            'TEST 04 FAILED: Product type filter';

    END IF;

    RAISE NOTICE 'TEST 04 PASSED: Product type filter';


    -- ========================================================
    -- TEST 05: Age Group Filter
    -- ========================================================

    SELECT s.group_name

    INTO v_age_group

    FROM public.get_sale_order_summary(
        p_group_by => 'age_group'
    ) AS s

    LIMIT 1;


    IF NOT EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'age_group',
            p_age_group => v_age_group

        )

    ) OR EXISTS (

        SELECT 1

        FROM public.get_sale_order_summary(

            p_group_by => 'age_group',
            p_age_group => v_age_group

        ) AS s

        WHERE s.group_name <> v_age_group

    ) THEN

        RAISE EXCEPTION
            'TEST 05 FAILED: Age group filter';

    END IF;

    RAISE NOTICE 'TEST 05 PASSED: Age group filter';


    -- ========================================================
    -- TEST 06-09: Order Status Filters
    -- ========================================================

    FOREACH v_status IN ARRAY ARRAY[

        'COMPLETED',
        'CANCELLED',
        'PACKING',
        'ALL'

    ]

    LOOP

        SELECT COUNT(DISTINCT so.id)

        INTO v_expected_orders

        FROM public.sale_order AS so

        JOIN public.member AS m
            ON m.id = so.member_id

        JOIN public.sale_order_item AS soi
            ON soi.sale_order_id = so.id

        JOIN public.product AS p
            ON p.id = soi.product_id

        WHERE

            v_status = 'ALL'

            OR so.status::TEXT = v_status;


        SELECT k.total_orders

        INTO v_actual_orders

        FROM public.get_sale_order_kpi(

            p_status => v_status

        ) AS k;


        IF v_actual_orders IS DISTINCT FROM
            v_expected_orders
        THEN

            RAISE EXCEPTION
                'Status filter failed: %',
                v_status;

        END IF;

        RAISE NOTICE
            'PASSED: Status filter %',
            v_status;

    END LOOP;


    -- ========================================================
    -- TEST 10: Combined Filters
    -- ========================================================

    SELECT COALESCE(

        ROUND(
            SUM(
                soi.quantity::NUMERIC * p.unit_price
            ),
            2
        ),

        0

    )

    INTO v_expected

    FROM public.sale_order AS so

    JOIN public.member AS m
        ON m.id = so.member_id

    JOIN public.sale_order_item AS soi
        ON soi.sale_order_id = so.id

    JOIN public.product AS p
        ON p.id = soi.product_id

    WHERE so.status = 'COMPLETED'

      AND so.order_datetime::DATE
          BETWEEN v_start_date AND v_end_date

      AND UPPER(m.gender::TEXT)
          = UPPER(v_gender)

      AND LOWER(p.product_type::TEXT)
          = LOWER(v_product_type);


    SELECT k.total_revenue

    INTO v_actual

    FROM public.get_sale_order_kpi(

        p_start_date => v_start_date,
        p_end_date => v_end_date,

        p_gender => v_gender,
        p_product_type => v_product_type,

        p_status => 'COMPLETED'

    ) AS k;


    IF v_actual IS DISTINCT FROM v_expected THEN

        RAISE EXCEPTION
            'TEST 10 FAILED: Combined filters';

    END IF;

    RAISE NOTICE 'TEST 10 PASSED: Combined filters';


    -- ========================================================
    -- TEST 11-22: Numeric Sorting
    -- Six numeric fields, both directions
    -- ========================================================

    FOREACH v_sort_field IN ARRAY ARRAY[

        'total_orders',
        'unique_customers',
        'unique_products',
        'total_quantity',
        'total_revenue',
        'average_order_value'

    ]

    LOOP

        FOREACH v_direction IN ARRAY ARRAY[
            'ASC',
            'DESC'
        ]

        LOOP

            IF EXISTS (

                SELECT 1

                FROM (

                    SELECT

                        values_data.metric,

                        LAG(values_data.metric) OVER (

                            ORDER BY values_data.ordinality

                        ) AS previous_metric

                    FROM (

                        SELECT

                            s.ordinality,

                            CASE v_sort_field

                                WHEN 'total_orders'
                                    THEN s.total_orders::NUMERIC

                                WHEN 'unique_customers'
                                    THEN s.unique_customers::NUMERIC

                                WHEN 'unique_products'
                                    THEN s.unique_products::NUMERIC

                                WHEN 'total_quantity'
                                    THEN s.total_quantity::NUMERIC

                                WHEN 'total_revenue'
                                    THEN s.total_revenue

                                WHEN 'average_order_value'
                                    THEN s.average_order_value

                            END AS metric

                        FROM public.get_sale_order_summary(

                            p_group_by => 'product',

                            p_sort_by => v_sort_field,

                            p_sort_direction => v_direction

                        ) WITH ORDINALITY AS s

                    ) AS values_data

                ) AS ordered_data

                WHERE

                    (
                        v_direction = 'ASC'

                        AND ordered_data.metric
                            < ordered_data.previous_metric
                    )

                    OR

                    (
                        v_direction = 'DESC'

                        AND ordered_data.metric
                            > ordered_data.previous_metric
                    )

            ) THEN

                RAISE EXCEPTION
                    'Sorting failed: % %',
                    v_sort_field,
                    v_direction;

            END IF;

            RAISE NOTICE
                'PASSED: Sorting % %',
                v_sort_field,
                v_direction;

        END LOOP;

    END LOOP;


    -- ========================================================
    -- TEST 23-26: Text and Date Sorting
    -- ========================================================

    FOREACH v_direction IN ARRAY ARRAY['ASC', 'DESC']

    LOOP

        IF EXISTS (

            SELECT 1

            FROM (

                SELECT

                    s.group_name,

                    LAG(s.group_name) OVER (
                        ORDER BY s.ordinality
                    ) AS previous_name

                FROM public.get_sale_order_summary(

                    p_group_by => 'month',
                    p_sort_by => 'group_name',
                    p_sort_direction => v_direction

                ) WITH ORDINALITY AS s

            ) AS ordered_data

            WHERE

                (
                    v_direction = 'ASC'
                    AND ordered_data.group_name
                        < ordered_data.previous_name
                )

                OR

                (
                    v_direction = 'DESC'
                    AND ordered_data.group_name
                        > ordered_data.previous_name
                )

        ) THEN

            RAISE EXCEPTION
                'Text sorting failed: %',
                v_direction;

        END IF;

        RAISE NOTICE
            'PASSED: Text sorting %',
            v_direction;


        IF EXISTS (

            SELECT 1

            FROM (

                SELECT

                    s.latest_order_date,

                    LAG(s.latest_order_date) OVER (
                        ORDER BY s.ordinality
                    ) AS previous_date

                FROM public.get_sale_order_summary(

                    p_group_by => 'product',
                    p_sort_by => 'latest_order_date',
                    p_sort_direction => v_direction

                ) WITH ORDINALITY AS s

            ) AS ordered_data

            WHERE

                (
                    v_direction = 'ASC'
                    AND ordered_data.latest_order_date
                        < ordered_data.previous_date
                )

                OR

                (
                    v_direction = 'DESC'
                    AND ordered_data.latest_order_date
                        > ordered_data.previous_date
                )

        ) THEN

            RAISE EXCEPTION
                'Date sorting failed: %',
                v_direction;

        END IF;

        RAISE NOTICE
            'PASSED: Date sorting %',
            v_direction;

    END LOOP;


    -- ========================================================
    -- TEST 27: Empty Result KPI
    -- ========================================================

    SELECT MAX(order_datetime)::DATE + 1

    INTO v_end_date

    FROM public.sale_order;


    IF NOT EXISTS (

        SELECT 1

        FROM public.get_sale_order_kpi(

            p_start_date => v_end_date

        ) AS k

        WHERE k.total_orders = 0

          AND k.total_revenue = 0

          AND k.total_quantity = 0

          AND k.unique_customers = 0

          AND k.unique_products = 0

          AND k.average_order_value = 0

          AND k.latest_order_date IS NULL

    ) THEN

        RAISE EXCEPTION
            'TEST 27 FAILED: Empty result KPI';

    END IF;

    RAISE NOTICE 'TEST 27 PASSED: Empty result KPI';


    -- ========================================================
    -- TEST 28-35: Parameter Validation
    -- ========================================================

    FOR v_test IN

        SELECT *

        FROM (

            VALUES

            (
                'Invalid grouping',
                'SELECT * FROM public.get_sale_order_summary(
                    p_group_by => ''invalid''
                )',
                'Invalid grouping dimension.'
            ),

            (
                'Invalid date range',
                'SELECT * FROM public.get_sale_order_summary(
                    p_start_date => ''2025-12-31'',
                    p_end_date => ''2025-01-01''
                )',
                'Start date cannot be later than end date.'
            ),

            (
                'Invalid gender',
                'SELECT * FROM public.get_sale_order_summary(
                    p_gender => ''__invalid_gender__''
                )',
                'Invalid gender filter.'
            ),

            (
                'Invalid age group',
                'SELECT * FROM public.get_sale_order_summary(
                    p_age_group => ''invalid''
                )',
                'Invalid age group.'
            ),

            (
                'Invalid product type',
                'SELECT * FROM public.get_sale_order_summary(
                    p_product_type => ''__invalid_type__''
                )',
                'Invalid product type.'
            ),

            (
                'Invalid status',
                'SELECT * FROM public.get_sale_order_summary(
                    p_status => ''invalid''
                )',
                'Invalid order status.'
            ),

            (
                'Invalid sort field',
                'SELECT * FROM public.get_sale_order_summary(
                    p_sort_by => ''invalid''
                )',
                'Invalid sorting field.'
            ),

            (
                'Invalid sort direction',
                'SELECT * FROM public.get_sale_order_summary(
                    p_sort_direction => ''invalid''
                )',
                'Invalid sorting direction.'
            )

        ) AS tests(
            test_name,
            test_sql,
            expected_error
        )

    LOOP

        BEGIN

            EXECUTE v_test.test_sql;

            RAISE EXCEPTION
                'Validation failed: %',
                v_test.test_name;

        EXCEPTION WHEN raise_exception THEN

            IF SQLERRM IS DISTINCT FROM
                v_test.expected_error
            THEN

                RAISE;

            END IF;

        END;

        RAISE NOTICE
            'PASSED: %',
            v_test.test_name;

    END LOOP;


    RAISE NOTICE
        '========================================';

    RAISE NOTICE
        'ALL 35 ADVANCED SUMMARY TESTS PASSED';

    RAISE NOTICE
        '========================================';

END;
$$;

ROLLBACK;