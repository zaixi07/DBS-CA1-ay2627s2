const pool = require('../config/database');

// Create a new review
async function createReview(memberId, productId, rating, content) {
    const sql = `
        SELECT public.create_review($1, $2, $3, $4)
        AS review_id;
    `;

    const result = await pool.query(sql, [
        memberId,
        productId,
        rating,
        content
    ]);

    return result.rows[0];
}


// Retrieve all reviews belonging to a member
async function getReviews(memberId) {
    const sql = `
        SELECT *
        FROM public.get_reviews($1);
    `;

    const result = await pool.query(sql, [memberId]);

    return result.rows;
}


// Update an existing review
async function updateReview(memberId, reviewId, rating, content) {
    const sql = `
        SELECT public.update_review($1, $2, $3, $4)
        AS review_id;
    `;

    const result = await pool.query(sql, [
        memberId,
        reviewId,
        rating,
        content
    ]);

    return result.rows[0];
}


// Delete an existing review
async function deleteReview(memberId, reviewId) {
    const sql = `
        SELECT public.delete_review($1, $2)
        AS review_id;
    `;

    const result = await pool.query(sql, [
        memberId,
        reviewId
    ]);

    return result.rows[0];
}


module.exports = {
    createReview,
    getReviews,
    updateReview,
    deleteReview
};