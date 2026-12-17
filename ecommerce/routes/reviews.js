const express = require('express');
const router = express.Router();

const reviewController = require('../controllers/reviewController');
const { verifyToken } = require('../middleware/auth');


// ============================================================
// Review Routes
// All review operations require authentication.
// ============================================================

// CREATE: Create a new review
router.post(
    '/',
    verifyToken,
    reviewController.createReview
);


// READ: Retrieve all reviews of the logged-in member
router.get(
    '/',
    verifyToken,
    reviewController.getReviews
);


// UPDATE: Update an existing review
router.put(
    '/:id',
    verifyToken,
    reviewController.updateReview
);


// DELETE: Delete an existing review
router.delete(
    '/:id',
    verifyToken,
    reviewController.deleteReview
);


module.exports = router;