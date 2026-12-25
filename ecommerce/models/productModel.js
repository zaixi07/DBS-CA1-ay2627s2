const { query } = require("../config/database");

const getAllProducts = async () => {
    const result = await query(`
        SELECT *
        FROM public.product
        ORDER BY id
    `);

    return result.rows;
};

const getProductById = async (id) => {
    const result = await query(`
        SELECT *
        FROM public.product
        WHERE id = $1
    `, [id]);

    return result.rows[0];
};

const getProductWithReviews = async (id) => {
    const product = await query(`
        SELECT *
        FROM public.product
        WHERE id = $1
    `, [id]);

    if (!product.rows[0]) {
        return { product: null, reviews: [] };
    }

    const reviews = await query(`
        SELECT
            r.id AS "reviewId",
            r.member_id AS "memberId",
            r.product_id AS "productId",
            m.username,
            r.rating,
            r.content,
            COUNT(c.id) AS "commentCount"

        FROM public.review AS r

        JOIN public.member AS m
            ON r.member_id = m.id

        LEFT JOIN public.comment AS c
            ON c.review_id = r.id

        WHERE r.product_id = $1

        GROUP BY
            r.id,
            r.member_id,
            r.product_id,
            m.username,
            r.rating,
            r.content

        ORDER BY r.id DESC
    `, [id]);

    return {
        product: product.rows[0],
        reviews: reviews.rows
    };
};

module.exports = {
    getAllProducts,
    getProductById,
    getProductWithReviews
};