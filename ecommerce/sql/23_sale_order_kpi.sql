-- ============================================================
-- Commit 18: Overall Dashboard KPI Function
-- ============================================================

CREATE OR REPLACE FUNCTION public.get_sale_order_kpi(

    p_start_date DATE DEFAULT NULL,
    p_end_date DATE DEFAULT NULL,

    p_gender TEXT DEFAULT NULL,
    p_age_group TEXT DEFAULT NULL,
    p_product_type TEXT DEFAULT NULL,

    p_status TEXT DEFAULT 'COMPLETED'

)
RETURNS TABLE (

    total_orders BIGINT,
    unique_customers BIGINT,
    unique_products BIGINT,
    total_quantity BIGINT,
    total_revenue NUMERIC,
    average_order_value NUMERIC,
    latest_order_date TIMESTAMP

)
LANGUAGE sql
STABLE
AS $$

    WITH overall_summary AS (

        SELECT *

        FROM public.get_sale_order_summary(

            p_group_by => 'overall',

            p_start_date => p_start_date,
            p_end_date => p_end_date,

            p_gender => p_gender,
            p_age_group => p_age_group,
            p_product_type => p_product_type,

            p_status => p_status

        )

    )

    SELECT

        COALESCE(
            MAX(s.total_orders),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.unique_customers),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.unique_products),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.total_quantity),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.total_revenue),
            0
        )::NUMERIC,

        COALESCE(
            MAX(s.average_order_value),
            0
        )::NUMERIC,

        MAX(s.latest_order_date)

    FROM overall_summary AS s;

$$;