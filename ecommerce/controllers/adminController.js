const adminModel = require("../models/adminModel");

// ============================================================
// Extract and Validate Query Parameters
// ============================================================

function extractFilters(query) {

    const normalize = value => {

        if (value === undefined || value === null) {
            return null;
        }

        // Reject arrays, objects and other invalid input types
        if (typeof value !== "string") {

            const error = new Error(
                "Invalid filter parameter format."
            );

            error.statusCode = 400;

            throw error;
        }

        const trimmed = value.trim();

        return trimmed === "" ? null : trimmed;
    };

    return {
        groupBy:
            normalize(query.groupBy) ?? "product_type",

        startDate:
            normalize(query.startDate) ?? null,

        endDate:
            normalize(query.endDate) ?? null,

        gender:
            normalize(query.gender) ?? null,

        ageGroup:
            normalize(query.ageGroup) ?? null,

        productType:
            normalize(query.productType) ?? null,

        status:
            normalize(query.status) ?? "COMPLETED",

        sortBy:
            normalize(query.sortBy) ?? "total_revenue",

        sortDirection:
            normalize(query.sortDirection) ?? "DESC"
    };
}

// ============================================================
// Standardize Dashboard Response Fields
// ============================================================

function normalizeSummary(row) {

    return {
        groupName:
            row.groupName ?? row.group_name,

        totalOrders:
            row.totalOrders ?? row.total_orders,

        uniqueCustomers:
            row.uniqueCustomers ?? row.unique_customers,

        uniqueProducts:
            row.uniqueProducts ?? row.unique_products,

        totalQuantity:
            row.totalQuantity ?? row.total_quantity,

        totalRevenue:
            row.totalRevenue ?? row.total_revenue,

        averageOrderValue:
            row.averageOrderValue ?? row.average_order_value,

        latestOrderDate:
            row.latestOrderDate ??
            row.latest_order_date ??
            null
    };
}

function normalizeKpi(row) {

    const result = normalizeSummary(row);

    delete result.groupName;

    return result;
}

// ============================================================
// Centralized Error Handling
// ============================================================

const validationErrors = new Set([
    "Invalid grouping dimension.",
    "Start date cannot be later than end date.",
    "Invalid gender filter.",
    "Invalid age group.",
    "Invalid product type.",
    "Invalid order status.",
    "Invalid sorting field.",
    "Invalid sorting direction."
]);

function handleError(error, res) {

    // Invalid query parameter format
    if (
        error.statusCode === 400 &&
        error.message === "Invalid filter parameter format."
    ) {
        return res.status(400).json({
            success: false,
            message: error.message
        });
    }

    // Business validation errors from PostgreSQL
    if (
        error.code === "P0001" &&
        validationErrors.has(error.message)
    ) {
        return res.status(400).json({
            success: false,
            message: error.message
        });
    }

    // Invalid dates
    if (
        error.code === "22007" ||
        error.code === "22008"
    ) {
        return res.status(400).json({
            success: false,
            message: "Invalid date format or date value."
        });
    }

    // Invalid input types
    if (
        error.code === "22P02" ||
        error.code === "22003"
    ) {
        return res.status(400).json({
            success: false,
            message: "Invalid input format."
        });
    }

    // Log limited error information
    console.error("Dashboard operation failed:", {
        code: error.code || "UNKNOWN_ERROR"
    });

    return res.status(500).json({
        success: false,
        message: "An unexpected server error occurred."
    });
}

// ============================================================
// GET Sales Summary
// ============================================================

const getSaleOrderSummary = async (req, res) => {

    try {

        const filters = extractFilters(req.query);

        const rows = await adminModel
            .getSaleOrderSummary(filters);

        const summary = rows.map(normalizeSummary);

        return res.status(200).json({
            success: true,
            filters,
            count: summary.length,
            data: summary
        });

    } catch (error) {

        return handleError(error, res);

    }
};

// ============================================================
// GET Sales KPI
// ============================================================

const getSaleOrderKpi = async (req, res) => {

    try {

        const filters = extractFilters(req.query);

        const row = await adminModel
            .getSaleOrderKpi(filters);

        return res.status(200).json({
            success: true,
            filters,
            data: normalizeKpi(row)
        });

    } catch (error) {

        return handleError(error, res);

    }
};

// ============================================================
// GET Complete Dashboard
// ============================================================

const getSalesDashboard = async (req, res) => {

    try {

        const filters = extractFilters(req.query);

        const result = await adminModel
            .getSalesDashboard(filters);

        const summary = result.summary
            .map(normalizeSummary);

        const kpi = normalizeKpi(result.kpi);

        return res.status(200).json({
            success: true,
            filters,
            count: summary.length,
            data: {
                kpi,
                summary
            }
        });

    } catch (error) {

        return handleError(error, res);

    }
};

module.exports = {
    getSaleOrderSummary,
    getSaleOrderKpi,
    getSalesDashboard
};