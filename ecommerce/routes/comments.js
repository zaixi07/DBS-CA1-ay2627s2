const express = require("express");
const router = express.Router();

const commentController = require(
    "../controllers/commentController"
);

const { verifyToken } = require("../middleware/auth");

// Create a comment or reply
router.post(
    "/",
    verifyToken,
    commentController.createComment
);

// Retrieve all comments for a review
router.get(
    "/review/:reviewId",
    verifyToken,
    commentController.getComments
);

// Delete an owned comment
router.delete(
    "/:id",
    verifyToken,
    commentController.deleteComment
);

module.exports = router;