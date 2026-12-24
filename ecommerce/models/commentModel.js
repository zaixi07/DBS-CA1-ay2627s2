const pool = require("../config/database");

// Create a top-level comment or nested reply
async function createComment(
    memberId,
    reviewId,
    content,
    parentCommentId = null
) {
    const sql = `
        SELECT public.create_comment($1, $2, $3, $4)
        AS "commentId";
    `;

    const result = await pool.query(sql, [
        memberId,
        reviewId,
        content,
        parentCommentId
    ]);

    return result.rows[0];
}

// Retrieve hierarchical comments for a review
async function getComments(reviewId) {
    const sql = `
        SELECT
            comment_id AS "commentId",
            review_id AS "reviewId",
            member_id AS "memberId",
            username,
            parent_comment_id AS "parentCommentId",
            content,
            depth,
            comment_path AS "commentPath"
        FROM public.get_comments($1)
        ORDER BY comment_path;
    `;

    const result = await pool.query(sql, [reviewId]);

    return result.rows;
}

// Delete a comment owned by the authenticated member
async function deleteComment(memberId, commentId) {
    const sql = `
        SELECT public.delete_comment($1, $2)
        AS "commentId";
    `;

    const result = await pool.query(sql, [
        memberId,
        commentId
    ]);

    return result.rows[0];
}

module.exports = {
    createComment,
    getComments,
    deleteComment
};