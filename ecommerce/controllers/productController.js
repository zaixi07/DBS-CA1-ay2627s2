const productModel = require("../models/productModel");

// ============================================================
// Centralized Error Handling
// ============================================================

function handleError(error, res) {

    // Invalid input format or numeric overflow
    if (
        error.code === "22P02" ||
        error.code === "22003"
    ) {
        return res.status(400).json({
            success: false,
            message: "Invalid product ID."
        });
    }

    // Log limited error information
    console.error("Product operation failed:", {
        code: error.code || "UNKNOWN_ERROR"
    });

    return res.status(500).json({
        success: false,
        message: "Server error."
    });
}

// ============================================================
// RETRIEVE ALL PRODUCTS
// ============================================================

const getAllProducts = async (req, res) => {

    try {

        const products = await productModel.getAllProducts();

        return res.status(200).json({
            success: true,
            products
        });

    } catch (error) {

        return handleError(error, res);

    }
};

// ============================================================
// RETRIEVE PRODUCT WITH REVIEWS
// ============================================================

const getProductById = async (req, res) => {

    try {

        const { id } = req.params;

        // Validate product ID format and range
        const productId = Number(id);

        if (
            !/^\d+$/.test(id) ||
            !Number.isSafeInteger(productId) ||
            productId <= 0 ||
            productId > 2147483647
        ) {
            return res.status(400).json({
                success: false,
                message: "Invalid product ID."
            });
        }

        const data = await productModel
            .getProductWithReviews(productId);

        // Validate product existence
        if (!data.product) {
            return res.status(404).json({
                success: false,
                message: "Product not found."
            });
        }

        return res.status(200).json({
            success: true,
            ...data
        });

    } catch (error) {

        return handleError(error, res);

    }
};

module.exports = {
    getAllProducts,
    getProductById
};