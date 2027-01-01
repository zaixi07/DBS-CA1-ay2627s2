const reviewModel = require('../models/reviewModel');


// Map database business errors to HTTP status codes
const businessErrors = new Map([
    ['Member does not exist.', 404],
    ['Product does not exist.', 404],
    ['Review does not exist.', 404],

    ['Rating must be between 1 and 5.', 400],
    ['Review content cannot be empty.', 400],

    ['Only products from completed orders can be reviewed.', 403],
    ['You can only update your own reviews.', 403],
    ['You can only delete your own reviews.', 403],

    ['You have already reviewed this product.', 409]
]);


// Centralized database error response
function handleDatabaseError(res, error) {

    if (
        error.code === 'P0001' &&
        businessErrors.has(error.message)
    ) {
        return res.status(
            businessErrors.get(error.message)
        ).json({
            success: false,
            message: error.message
        });
    }

    // Invalid PostgreSQL input format
    if (error.code === '22P02' || error.code === '22003') {
        return res.status(400).json({
            success: false,
            message: 'Invalid input format.'
        });
    }

    // Log limited error information
    console.error('Review operation failed:', {
        code: error.code || 'UNKNOWN_ERROR'
    });

    return res.status(500).json({
        success: false,
        message: 'An unexpected server error occurred.'
    });
}


// ============================================================
// CREATE REVIEW
// ============================================================

async function createReview(req, res) {
    try {

        const memberId = req.user.id;

        const {
            product_id,
            rating,
            content
        } = req.body;

        const review = await reviewModel.createReview(
            memberId,
            product_id,
            rating,
            content
        );

        return res.status(201).json({
            success: true,
            message: 'Review created successfully.',
            data: review
        });

    } catch (error) {

        return handleDatabaseError(res, error);

    }
}


// ============================================================
// RETRIEVE REVIEWS
// ============================================================

async function getReviews(req, res) {
    try {

        const memberId = req.user.id;

        const reviews = await reviewModel.getReviews(
            memberId
        );

        return res.status(200).json({
            success: true,
            count: reviews.length,
            data: reviews
        });

    } catch (error) {

        return handleDatabaseError(res, error);

    }
}


// ============================================================
// UPDATE REVIEW
// ============================================================

async function updateReview(req, res) {
    try {

        const memberId = req.user.id;
        const reviewId = req.params.id;

        const {
            rating,
            content
        } = req.body;

        const review = await reviewModel.updateReview(
            memberId,
            reviewId,
            rating,
            content
        );

        return res.status(200).json({
            success: true,
            message: 'Review updated successfully.',
            data: review
        });

    } catch (error) {

        return handleDatabaseError(res, error);

    }
}


// ============================================================
// DELETE REVIEW
// ============================================================

async function deleteReview(req, res) {
    try {

        const memberId = req.user.id;
        const reviewId = req.params.id;

        const review = await reviewModel.deleteReview(
            memberId,
            reviewId
        );

        return res.status(200).json({
            success: true,
            message: 'Review deleted successfully.',
            data: review
        });

    } catch (error) {

        return handleDatabaseError(res, error);

    }
}


module.exports = {
    createReview,
    getReviews,
    updateReview,
    deleteReview
};