const commentModel = require("../models/commentModel");

// Map database business errors to HTTP status codes
const errorStatusMap = new Map([
    ["Member does not exist.", 404],
    ["Review does not exist.", 404],
    ["Comment does not exist.", 404],
    ["Parent comment does not exist.", 404],

    ["Comment content cannot be empty.", 400],
    ["Parent comment must belong to the same review.", 400],

    ["You cannot comment directly on your own review.", 403],
    ["Review authors can only reply to comments from other members.", 403],
    ["You can only delete your own comments.", 403]
]);

// Centralized database error handling
function handleDatabaseError(error, res) {
    if (
        error.code === "P0001" &&
        errorStatusMap.has(error.message)
    ) {
        return res.status(
            errorStatusMap.get(error.message)
        ).json({
            success: false,
            message: error.message
        });
    }

    // Invalid data type or numeric overflow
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
    console.error("Comment operation failed:", {
        code: error.code || "UNKNOWN_ERROR"
    });

    return res.status(500).json({
        success: false,
        message: "An unexpected server error occurred."
    });
}

// ============================================================
// CREATE COMMENT
// POST /api/comments
// ============================================================

async function createComment(req, res) {
    try {
        const memberId = req.user.id;

        const {
            reviewId,
            content,
            parentCommentId = null
        } = req.body;

        const comment = await commentModel.createComment(
            memberId,
            reviewId,
            content,
            parentCommentId
        );

        return res.status(201).json({
            success: true,
            message: "Comment created successfully.",
            data: comment
        });

    } catch (error) {
        return handleDatabaseError(error, res);
    }
}

// ============================================================
// RETRIEVE COMMENTS
// GET /api/comments/review/:reviewId
// ============================================================

async function getComments(req, res) {
    try {
        const reviewId = req.params.reviewId;

        const comments = await commentModel.getComments(
            reviewId
        );

        return res.status(200).json({
            success: true,
            count: comments.length,
            data: comments
        });

    } catch (error) {
        return handleDatabaseError(error, res);
    }
}

// ============================================================
// DELETE COMMENT
// DELETE /api/comments/:id
// ============================================================

async function deleteComment(req, res) {
    try {
        const memberId = req.user.id;
        const commentId = req.params.id;

        const comment = await commentModel.deleteComment(
            memberId,
            commentId
        );

        return res.status(200).json({
            success: true,
            message: "Comment deleted successfully.",
            data: comment
        });

    } catch (error) {
        return handleDatabaseError(error, res);
    }
}

module.exports = {
    createComment,
    getComments,
    deleteComment
};