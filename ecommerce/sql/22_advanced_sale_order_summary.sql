-- ============================================================
-- Commit 18: Advanced Sales Order Summary
-- Multi-dimensional filtering, grouping and sorting
-- ============================================================

BEGIN;

DROP FUNCTION IF EXISTS public.get_sale_order_summary(TEXT);

CREATE OR REPLACE FUNCTION public.get_sale_order_summary(

    p_group_by TEXT DEFAULT 'product_type',

    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,

    p_gender TEXT DEFAULT NULL,
    p_age_group TEXT DEFAULT NULL,
    p_product_type TEXT DEFAULT NULL,

    p_status TEXT DEFAULT 'COMPLETED',

    p_sort_by TEXT DEFAULT 'total_revenue',
    p_sort_direction TEXT DEFAULT 'DESC'

)
RETURNS TABLE (

    group_name TEXT,
    total_orders BIGINT,
    unique_customers BIGINT,
    unique_products BIGINT,
    total_quantity BIGINT,
    total_revenue NUMERIC,
    average_order_value NUMERIC,
    latest_order_date TIMESTAMP

)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN

    -- ========================================================
    -- 1. Parameter Validation
    -- ========================================================

    IF p_group_by IS NULL
       OR p_group_by NOT IN (
           'overall',
           'product_type',
           'product',
           'gender',
           'age_group',
           'month',
           'member'
       )
    THEN
        RAISE EXCEPTION
            'Invalid grouping dimension.';
    END IF;


    IF p_start_date IS NOT NULL
       AND p_end_date IS NOT NULL
       AND p_start_date > p_end_date
    THEN
        RAISE EXCEPTION
            'Start date cannot be later than end date.';
    END IF;


    IF p_gender IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.member AS m
           WHERE UPPER(m.gender::TEXT)
               = UPPER(p_gender)
       )
    THEN
        RAISE EXCEPTION
            'Invalid gender filter.';
    END IF;


    IF p_age_group IS NOT NULL
       AND p_age_group NOT IN (
           'Under 18',
           '18-24',
           '25-34',
           '35-44',
           '45-54',
           '55-64',
           '65+',
           'Unknown'
       )
    THEN
        RAISE EXCEPTION
            'Invalid age group.';
    END IF;


    IF p_product_type IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.product AS p
           WHERE LOWER(p.product_type::TEXT)
               = LOWER(p_product_type)
       )
    THEN
        RAISE EXCEPTION
            'Invalid product type.';
    END IF;


    IF p_status IS NULL
       OR UPPER(p_status) NOT IN (
           'COMPLETED',
           'CANCELLED',
           'PACKING',
           'ALL'
       )
    THEN
        RAISE EXCEPTION
            'Invalid order status.';
    END IF;


    IF p_sort_by IS NULL
       OR p_sort_by NOT IN (
           'group_name',
           'total_orders',
           'unique_customers',
           'unique_products',
           'total_quantity',
           'total_revenue',
           'average_order_value',
           'latest_order_date'
       )
    THEN
        RAISE EXCEPTION
            'Invalid sorting field.';
    END IF;


    IF p_sort_direction IS NULL
       OR UPPER(p_sort_direction) NOT IN (
           'ASC',
           'DESC'
       )
    THEN
        RAISE EXCEPTION
            'Invalid sorting direction.';
    END IF;


    -- ========================================================
    -- 2. Join and Prepare Sales Data
    -- ========================================================

    RETURN QUERY

    WITH sales_data AS (

        SELECT

            so.id AS order_id,
            m.id AS member_id,
            p.id AS product_id,

            m.username,
            m.gender,

            p.name AS product_name,
            p.product_type,

            so.order_datetime,
            soi.quantity,

            soi.quantity::NUMERIC
                * p.unit_price AS line_revenue,

            EXTRACT(
                YEAR FROM AGE(
                    so.order_datetime::DATE,
                    m.dob::DATE
                )
            )::INTEGER AS member_age

        FROM public.sale_order AS so

        JOIN public.member AS m
            ON so.member_id = m.id

        JOIN public.sale_order_item AS soi
            ON soi.sale_order_id = so.id

        JOIN public.product AS p
            ON soi.product_id = p.id

        WHERE

            (
                UPPER(p_status) = 'ALL'
                OR so.status::TEXT = UPPER(p_status)
            )

            AND (
                p_start_date IS NULL
                OR so.order_datetime >= p_start_date
            )

            AND (
                p_end_date IS NULL
                OR so.order_datetime
                    < p_end_date + INTERVAL '1 day'
            )

            AND (
                p_gender IS NULL
                OR UPPER(m.gender::TEXT)
                    = UPPER(p_gender)
            )

            AND (
                p_product_type IS NULL
                OR LOWER(p.product_type::TEXT)
                    = LOWER(p_product_type)
            )

    ),


    -- ========================================================
    -- 3. Calculate Age Groups
    -- ========================================================

    classified_data AS (

        SELECT
            sd.*,

            CASE

                WHEN sd.member_age IS NULL
                    OR sd.member_age < 0
                    THEN 'Unknown'

                WHEN sd.member_age < 18
                    THEN 'Under 18'

                WHEN sd.member_age <= 24
                    THEN '18-24'

                WHEN sd.member_age <= 34
                    THEN '25-34'

                WHEN sd.member_age <= 44
                    THEN '35-44'

                WHEN sd.member_age <= 54
                    THEN '45-54'

                WHEN sd.member_age <= 64
                    THEN '55-64'

                ELSE '65+'

            END AS age_category

        FROM sales_data AS sd

    ),


    -- ========================================================
    -- 4. Apply Age Filter and Dynamic Grouping
    -- ========================================================

    grouped_data AS (

        SELECT

            cd.*,

            CASE p_group_by

                WHEN 'overall' THEN
                    'Overall'

                WHEN 'product_type' THEN
                    COALESCE(
                        cd.product_type::TEXT,
                        'Unknown'
                    )

                WHEN 'product' THEN
                    CONCAT(
                        cd.product_name,
                        ' (#',
                        cd.product_id,
                        ')'
                    )

                WHEN 'gender' THEN
                    COALESCE(
                        cd.gender::TEXT,
                        'Unknown'
                    )

                WHEN 'age_group' THEN
                    cd.age_category

                WHEN 'month' THEN
                    TO_CHAR(
                        cd.order_datetime,
                        'YYYY-MM'
                    )

                WHEN 'member' THEN
                    CONCAT(
                        cd.username,
                        ' (#',
                        cd.member_id,
                        ')'
                    )

            END AS dimension_name

        FROM classified_data AS cd

        WHERE

            p_age_group IS NULL

            OR cd.age_category = p_age_group

    ),


    -- ========================================================
    -- 5. Aggregate Sales Metrics
    -- ========================================================

    summary_data AS (

        SELECT

            gd.dimension_name::TEXT AS dimension,

            COUNT(
                DISTINCT gd.order_id
            ) AS order_count,

            COUNT(
                DISTINCT gd.member_id
            ) AS customer_count,

            COUNT(
                DISTINCT gd.product_id
            ) AS product_count,

            SUM(
                gd.quantity
            )::BIGINT AS quantity_sum,

            ROUND(
                SUM(gd.line_revenue)::NUMERIC,
                2
            ) AS revenue_sum,

            ROUND(
                SUM(gd.line_revenue)::NUMERIC
                /
                NULLIF(
                    COUNT(DISTINCT gd.order_id),
                    0
                ),
                2
            ) AS average_value,

            MAX(
                gd.order_datetime
            )::TIMESTAMP AS latest_date

        FROM grouped_data AS gd

        GROUP BY gd.dimension_name

    )


    -- ========================================================
    -- 6. Return and Dynamically Sort Results
    -- ========================================================

    SELECT

        s.dimension,
        s.order_count,
        s.customer_count,
        s.product_count,
        s.quantity_sum,
        s.revenue_sum,
        s.average_value,
        s.latest_date

    FROM summary_data AS s

    ORDER BY

        -- Text sorting

        CASE
            WHEN p_sort_by = 'group_name'
             AND UPPER(p_sort_direction) = 'ASC'
            THEN s.dimension
        END ASC NULLS LAST,

        CASE
            WHEN p_sort_by = 'group_name'
             AND UPPER(p_sort_direction) = 'DESC'
            THEN s.dimension
        END DESC NULLS LAST,


        -- Numeric ascending sorting

        CASE
            WHEN UPPER(p_sort_direction) = 'ASC'
            THEN

                CASE p_sort_by

                    WHEN 'total_orders'
                        THEN s.order_count::NUMERIC

                    WHEN 'unique_customers'
                        THEN s.customer_count::NUMERIC

                    WHEN 'unique_products'
                        THEN s.product_count::NUMERIC

                    WHEN 'total_quantity'
                        THEN s.quantity_sum::NUMERIC

                    WHEN 'total_revenue'
                        THEN s.revenue_sum

                    WHEN 'average_order_value'
                        THEN s.average_value

                END

        END ASC NULLS LAST,


        -- Numeric descending sorting

        CASE
            WHEN UPPER(p_sort_direction) = 'DESC'
            THEN

                CASE p_sort_by

                    WHEN 'total_orders'
                        THEN s.order_count::NUMERIC

                    WHEN 'unique_customers'
                        THEN s.customer_count::NUMERIC

                    WHEN 'unique_products'
                        THEN s.product_count::NUMERIC

                    WHEN 'total_quantity'
                        THEN s.quantity_sum::NUMERIC

                    WHEN 'total_revenue'
                        THEN s.revenue_sum

                    WHEN 'average_order_value'
                        THEN s.average_value

                END

        END DESC NULLS LAST,


        -- Date sorting

        CASE
            WHEN p_sort_by = 'latest_order_date'
             AND UPPER(p_sort_direction) = 'ASC'
            THEN s.latest_date
        END ASC NULLS LAST,

        CASE
            WHEN p_sort_by = 'latest_order_date'
             AND UPPER(p_sort_direction) = 'DESC'
            THEN s.latest_date
        END DESC NULLS LAST,


        -- Deterministic tie-breaker

        s.dimension ASC;

END;
$$;

COMMIT;