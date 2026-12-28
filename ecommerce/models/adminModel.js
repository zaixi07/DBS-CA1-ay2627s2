const { query } = require("../config/database");

// ============================================================
// Retrieve Grouped Sales Summary
// ============================================================

const getSaleOrderSummary = async (filters = {}) => {

    const sql = `
        SELECT *
        FROM public.get_sale_order_summary(
            $1::TEXT,
            $2::DATE,
            $3::DATE,
            $4::TEXT,
            $5::TEXT,
            $6::TEXT,
            $7::TEXT,
            $8::TEXT,
            $9::TEXT
        );
    `;

    const params = [
        filters.groupBy ?? "product_type",
        filters.startDate ?? null,
        filters.endDate ?? null,
        filters.gender ?? null,
        filters.ageGroup ?? null,
        filters.productType ?? null,
        filters.status ?? "COMPLETED",
        filters.sortBy ?? "total_revenue",
        filters.sortDirection ?? "DESC"
    ];

    const result = await query(sql, params);

    return result.rows;
};

// ============================================================
// Retrieve Overall Sales KPI
// ============================================================

const getSaleOrderKpi = async (filters = {}) => {

    const sql = `
        SELECT *
        FROM public.get_sale_order_kpi(
            $1::DATE,
            $2::DATE,
            $3::TEXT,
            $4::TEXT,
            $5::TEXT,
            $6::TEXT
        );
    `;

    const params = [
        filters.startDate ?? null,
        filters.endDate ?? null,
        filters.gender ?? null,
        filters.ageGroup ?? null,
        filters.productType ?? null,
        filters.status ?? "COMPLETED"
    ];

    const result = await query(sql, params);

    return result.rows[0];
};

// ============================================================
// Retrieve Complete Dashboard Data
// ============================================================

const getSalesDashboard = async (filters = {}) => {

    const sql = `
        SELECT

            (
                SELECT COALESCE(
                    JSONB_AGG(
                        TO_JSONB(s)
                        ORDER BY s.ordinality
                    ),
                    '[]'::JSONB
                )
                FROM public.get_sale_order_summary(
                    $1::TEXT,
                    $2::DATE,
                    $3::DATE,
                    $4::TEXT,
                    $5::TEXT,
                    $6::TEXT,
                    $7::TEXT,
                    $8::TEXT,
                    $9::TEXT
                ) WITH ORDINALITY AS s
            ) AS summary,

            (
                SELECT TO_JSONB(k)
                FROM public.get_sale_order_kpi(
                    $2::DATE,
                    $3::DATE,
                    $4::TEXT,
                    $5::TEXT,
                    $6::TEXT,
                    $7::TEXT
                ) AS k
            ) AS kpi;
    `;

    const params = [
        filters.groupBy ?? "product_type",
        filters.startDate ?? null,
        filters.endDate ?? null,
        filters.gender ?? null,
        filters.ageGroup ?? null,
        filters.productType ?? null,
        filters.status ?? "COMPLETED",
        filters.sortBy ?? "total_revenue",
        filters.sortDirection ?? "DESC"
    ];

    const result = await query(sql, params);

    return result.rows[0];
};

module.exports = {
    getSaleOrderSummary,
    getSaleOrderKpi,
    getSalesDashboard
};