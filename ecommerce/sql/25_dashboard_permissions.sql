-- ============================================================
-- Commit 19: Dashboard Database Permissions
-- ============================================================

BEGIN;

GRANT USAGE ON SCHEMA public
TO ecommerce_user;

GRANT SELECT ON TABLE
    public.member,
    public.product,
    public.sale_order,
    public.sale_order_item
TO ecommerce_user;


-- Remove default public execution privileges

REVOKE EXECUTE ON FUNCTION
    public.get_sale_order_summary(
        TEXT,
        DATE,
        DATE,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT
    )
FROM PUBLIC;

REVOKE EXECUTE ON FUNCTION
    public.get_sale_order_kpi(
        DATE,
        DATE,
        TEXT,
        TEXT,
        TEXT,
        TEXT
    )
FROM PUBLIC;


-- Grant execution privileges to application role

GRANT EXECUTE ON FUNCTION
    public.get_sale_order_summary(
        TEXT,
        DATE,
        DATE,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT,
        TEXT
    )
TO ecommerce_user;

GRANT EXECUTE ON FUNCTION
    public.get_sale_order_kpi(
        DATE,
        DATE,
        TEXT,
        TEXT,
        TEXT,
        TEXT
    )
TO ecommerce_user;

COMMIT;