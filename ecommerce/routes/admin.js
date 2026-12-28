const express = require("express");

const router = express.Router();

const adminController = require(
    "../controllers/adminController"
);

const {
    verifyToken,
    verifyAdmin
} = require("../middleware/auth");

// All dashboard routes require administrator access.

router.use(verifyToken);
router.use(verifyAdmin);

// Retrieve grouped sales summary
router.get(
    "/sales-summary",
    adminController.getSaleOrderSummary
);

// Retrieve overall KPI
router.get(
    "/sales-kpi",
    adminController.getSaleOrderKpi
);

// Retrieve complete dashboard data
router.get(
    "/sales-dashboard",
    adminController.getSalesDashboard
);

module.exports = router;