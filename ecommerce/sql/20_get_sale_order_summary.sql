-- ============================================================
-- Commit 17: Sales Order Summary
-- Purpose: Multi-dimensional sales aggregation
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_sale_order_summary(
    p_group_by TEXT DEFAULT 'product_type'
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

    -- Validate grouping dimension
    IF p_group_by IS NULL
       OR p_group_by NOT IN (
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

    RETURN QUERY

    WITH sales_data AS (

        SELECT
            so.id AS order_id,
            m.id AS member_id,
            p.id AS product_id,

            m.username,
            m.gender,
            m.dob,

            p.name AS product_name,
            p.product_type,

            so.order_datetime,
            soi.quantity,
            p.unit_price,

            soi.quantity::NUMERIC
                * p.unit_price AS line_revenue,

            EXTRACT(
                YEAR FROM AGE(
                    so.order_datetime::DATE,
                    m.dob::DATE
                )
            )::INTEGER AS member_age

        FROM public.sale_order AS so

        INNER JOIN public.member AS m
            ON so.member_id = m.id

        INNER JOIN public.sale_order_item AS soi
            ON soi.sale_order_id = so.id

        INNER JOIN public.product AS p
            ON soi.product_id = p.id

        WHERE so.status = 'COMPLETED'

    ),

    grouped_data AS (

        SELECT
            sd.*,

            CASE p_group_by

                WHEN 'product_type' THEN
                    COALESCE(
                        sd.product_type::TEXT,
                        'Unknown'
                    )

                WHEN 'product' THEN
                    CONCAT(
                        sd.product_name,
                        ' (#',
                        sd.product_id,
                        ')'
                    )

                WHEN 'gender' THEN
                    COALESCE(
                        sd.gender::TEXT,
                        'Unknown'
                    )

                WHEN 'age_group' THEN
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
                    END

                WHEN 'month' THEN
                    TO_CHAR(
                        sd.order_datetime,
                        'YYYY-MM'
                    )

                WHEN 'member' THEN
                    CONCAT(
                        sd.username,
                        ' (#',
                        sd.member_id,
                        ')'
                    )

            END AS dimension_name

        FROM sales_data AS sd

    )

    SELECT

        gd.dimension_name::TEXT,

        COUNT(DISTINCT gd.order_id),

        COUNT(DISTINCT gd.member_id),

        COUNT(DISTINCT gd.product_id),

        SUM(gd.quantity)::BIGINT,

        ROUND(
            SUM(gd.line_revenue)::NUMERIC,
            2
        ),

        ROUND(
            SUM(gd.line_revenue)::NUMERIC
            /
            NULLIF(
                COUNT(DISTINCT gd.order_id),
                0
            ),
            2
        ),

        MAX(gd.order_datetime)::TIMESTAMP

    FROM grouped_data AS gd

    GROUP BY gd.dimension_name

    ORDER BY
        SUM(gd.line_revenue) DESC,
        gd.dimension_name ASC;

END;
$$;