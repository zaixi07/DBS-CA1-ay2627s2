--
-- PostgreSQL database dump
--

\restrict jiyHNDdSllBmpjmDR2ZvsRzoshKqBvM1c28Ycfk0Y5GbwdUdSWhOzczFKGjis1k

-- Dumped from database version 18.6
-- Dumped by pg_dump version 18.6

-- Started on 2027-01-01 15:35:42

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 250 (class 1255 OID 71241)
-- Name: create_comment(integer, integer, text, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_comment(p_member_id integer, p_review_id integer, p_content text, p_parent_comment_id integer DEFAULT NULL::integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_review_author_id INTEGER;
    v_parent_review_id INTEGER;
    v_parent_member_id INTEGER;
    v_comment_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate review existence
    SELECT member_id
    INTO v_review_author_id
    FROM public.review
    WHERE id = p_review_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 3. Validate comment content
    IF p_content IS NULL
       OR p_content !~ '[^[:space:]]'
    THEN
        RAISE EXCEPTION 'Comment content cannot be empty.';
    END IF;


    -- 4. Validate top-level comment
    IF p_parent_comment_id IS NULL THEN

        -- Review authors cannot comment directly
        -- on their own reviews
        IF p_member_id = v_review_author_id THEN
            RAISE EXCEPTION
                'You cannot comment directly on your own review.';
        END IF;

    ELSE

        -- 5. Validate parent comment existence
        SELECT review_id, member_id
        INTO v_parent_review_id, v_parent_member_id
        FROM public.comment
        WHERE id = p_parent_comment_id
        FOR KEY SHARE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Parent comment does not exist.';
        END IF;


        -- 6. Ensure parent belongs to the same review
        IF v_parent_review_id <> p_review_id THEN
            RAISE EXCEPTION
                'Parent comment must belong to the same review.';
        END IF;


        -- 7. Review authors may only reply to
        -- comments written by other members
        IF p_member_id = v_review_author_id
           AND p_member_id = v_parent_member_id
        THEN
            RAISE EXCEPTION
                'Review authors can only reply to comments from other members.';
        END IF;

    END IF;


    -- 8. Insert the comment
    INSERT INTO public.comment (
        review_id,
        member_id,
        parent_comment_id,
        content
    )
    VALUES (
        p_review_id,
        p_member_id,
        p_parent_comment_id,
        TRIM(p_content)
    )
    RETURNING id INTO v_comment_id;


    -- 9. Return the newly created comment ID
    RETURN v_comment_id;

END;
$$;


--
-- TOC entry 247 (class 1255 OID 63081)
-- Name: create_review(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_review(p_member_id integer, p_product_id integer, p_rating integer, p_review_text text) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_review_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate product existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.product
        WHERE id = p_product_id
    ) THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;


    -- 3. Validate rating range
    IF p_rating IS NULL
       OR p_rating NOT BETWEEN 1 AND 5 THEN

        RAISE EXCEPTION
            'Rating must be between 1 and 5.';

    END IF;


    -- 4. Validate review content
    IF p_review_text IS NULL
       OR p_review_text !~ '[^[:space:]]' THEN

        RAISE EXCEPTION
            'Review content cannot be empty.';

    END IF;


    -- 5. Validate completed purchase
    IF NOT EXISTS (
        SELECT 1
        FROM public.sale_order AS so
        INNER JOIN public.sale_order_item AS soi
            ON so.id = soi.sale_order_id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN

        RAISE EXCEPTION
            'Only products from completed orders can be reviewed.';

    END IF;


    -- 6. Prevent duplicate reviews
    IF EXISTS (
        SELECT 1
        FROM public.review
        WHERE member_id = p_member_id
          AND product_id = p_product_id
    ) THEN

        RAISE EXCEPTION
            'You have already reviewed this product.';

    END IF;


    -- 7. Insert new review
    BEGIN

        INSERT INTO public.review (
            member_id,
            product_id,
            rating,
            content
        )
        VALUES (
            p_member_id,
            p_product_id,
            p_rating,
            TRIM(p_review_text)
        )
        RETURNING id INTO v_review_id;

    EXCEPTION

        -- Handle concurrent duplicate submissions
        WHEN unique_violation THEN

            IF EXISTS (
                SELECT 1
                FROM public.review
                WHERE member_id = p_member_id
                  AND product_id = p_product_id
            ) THEN

                RAISE EXCEPTION
                    'You have already reviewed this product.';

            ELSE
                RAISE;
            END IF;

    END;


    -- 8. Return newly created review ID
    RETURN v_review_id;

END;
$$;


--
-- TOC entry 234 (class 1255 OID 71243)
-- Name: delete_comment(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_comment(p_member_id integer, p_comment_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
    v_review_id INTEGER;
    v_parent_comment_id INTEGER;
    v_deleted_comment_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member
        WHERE id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Retrieve the associated review
    SELECT review_id
    INTO v_review_id
    FROM public.comment
    WHERE id = p_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment does not exist.';
    END IF;


    -- 3. Lock the associated review
    -- Maintain consistent lock order with create_comment
    PERFORM 1
    FROM public.review
    WHERE id = v_review_id
    FOR KEY SHARE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 4. Retrieve and lock the target comment
    SELECT member_id, parent_comment_id
    INTO v_owner_id, v_parent_comment_id
    FROM public.comment
    WHERE id = p_comment_id
      AND review_id = v_review_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Comment does not exist.';
    END IF;


    -- 5. Validate comment ownership
    IF v_owner_id <> p_member_id THEN
        RAISE EXCEPTION
            'You can only delete your own comments.';
    END IF;


    -- 6. Reparent direct child comments
    -- Preserve comments written by other members
    UPDATE public.comment
    SET parent_comment_id = v_parent_comment_id
    WHERE parent_comment_id = p_comment_id
      AND review_id = v_review_id;


    -- 7. Delete the target comment only
    DELETE FROM public.comment
    WHERE id = p_comment_id
      AND member_id = p_member_id
    RETURNING id INTO v_deleted_comment_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to delete comment.';
    END IF;


    -- 8. Return deleted comment ID
    RETURN v_deleted_comment_id;

END;
$$;


--
-- TOC entry 233 (class 1255 OID 71240)
-- Name: delete_review(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_review(p_member_id integer, p_review_id integer) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
    v_deleted_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member AS m
        WHERE m.id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate review existence and lock the record
    SELECT r.member_id
    INTO v_owner_id
    FROM public.review AS r
    WHERE r.id = p_review_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 3. Validate review ownership
    IF v_owner_id IS DISTINCT FROM p_member_id THEN
        RAISE EXCEPTION
            'You can only delete your own reviews.';
    END IF;


    -- 4. Delete the review
    -- Associated comments are removed by ON DELETE CASCADE

    DELETE FROM public.review AS r
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_deleted_id;


    -- 5. Handle unexpected deletion failure
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to delete review.';
    END IF;


    -- 6. Return deleted review ID
    RETURN v_deleted_id;

END;
$$;


--
-- TOC entry 251 (class 1255 OID 71242)
-- Name: get_comments(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_comments(p_review_id integer) RETURNS TABLE(comment_id integer, review_id integer, member_id integer, username text, parent_comment_id integer, content text, depth integer, comment_path integer[])
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN

    -- 1. Validate review existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.review AS r
        WHERE r.id = p_review_id
    ) THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 2. Retrieve hierarchical comments
    RETURN QUERY

    WITH RECURSIVE comment_tree AS (

        -- Anchor member: retrieve top-level comments
        SELECT
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username::TEXT AS username,
            c.parent_comment_id,
            c.content::TEXT AS content,
            0 AS depth,
            ARRAY[c.id] AS comment_path

        FROM public.comment AS c

        INNER JOIN public.member AS m
            ON c.member_id = m.id

        WHERE c.review_id = p_review_id
          AND c.parent_comment_id IS NULL


        UNION ALL


        -- Recursive member: retrieve nested replies
        SELECT
            c.id AS comment_id,
            c.review_id,
            c.member_id,
            m.username::TEXT AS username,
            c.parent_comment_id,
            c.content::TEXT AS content,
            ct.depth + 1,
            ct.comment_path || c.id

        FROM public.comment AS c

        INNER JOIN comment_tree AS ct
            ON c.parent_comment_id = ct.comment_id

        INNER JOIN public.member AS m
            ON c.member_id = m.id

        WHERE c.review_id = p_review_id

          -- Prevent infinite recursion caused by cyclic data
          AND NOT (c.id = ANY(ct.comment_path))

    )

    -- 3. Return comments in hierarchical order
    SELECT
        ct.comment_id,
        ct.review_id,
        ct.member_id,
        ct.username,
        ct.parent_comment_id,
        ct.content,
        ct.depth,
        ct.comment_path

    FROM comment_tree AS ct

    ORDER BY ct.comment_path;

END;
$$;


--
-- TOC entry 248 (class 1255 OID 71238)
-- Name: get_reviews(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_reviews(p_member_id integer) RETURNS TABLE(review_id integer, member_id integer, username text, product_id integer, product_name text, product_image_url text, rating integer, content text, comment_count bigint)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member AS m
        WHERE m.id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Retrieve reviews with related information
    RETURN QUERY
    SELECT
        r.id::INTEGER,
        r.member_id::INTEGER,
        m.username::TEXT,
        r.product_id::INTEGER,
        p.name::TEXT,
        p.image_url::TEXT,
        r.rating::INTEGER,
        r.content::TEXT,
        COUNT(c.id)::BIGINT
    FROM public.review AS r

    INNER JOIN public.member AS m
        ON r.member_id = m.id

    INNER JOIN public.product AS p
        ON r.product_id = p.id

    LEFT JOIN public.comment AS c
        ON r.id = c.review_id

    -- 3. Retrieve only the specified member's reviews
    WHERE r.member_id = p_member_id

    -- 4. Aggregate associated comments
    GROUP BY
        r.id,
        r.member_id,
        m.username,
        r.product_id,
        p.name,
        p.image_url,
        r.rating,
        r.content

    -- 5. Display recently inserted reviews first
    ORDER BY r.id DESC;

END;
$$;


--
-- TOC entry 252 (class 1255 OID 71247)
-- Name: get_sale_order_kpi(date, date, text, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_kpi(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_gender text DEFAULT NULL::text, p_age_group text DEFAULT NULL::text, p_product_type text DEFAULT NULL::text, p_status text DEFAULT 'COMPLETED'::text) RETURNS TABLE(total_orders bigint, unique_customers bigint, unique_products bigint, total_quantity bigint, total_revenue numeric, average_order_value numeric, latest_order_date timestamp without time zone)
    LANGUAGE sql STABLE
    AS $$

    WITH overall_summary AS (

        SELECT *

        FROM public.get_sale_order_summary(

            p_group_by => 'overall',

            p_start_date => p_start_date,
            p_end_date => p_end_date,

            p_gender => p_gender,
            p_age_group => p_age_group,
            p_product_type => p_product_type,

            p_status => p_status

        )

    )

    SELECT

        COALESCE(
            MAX(s.total_orders),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.unique_customers),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.unique_products),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.total_quantity),
            0
        )::BIGINT,

        COALESCE(
            MAX(s.total_revenue),
            0
        )::NUMERIC,

        COALESCE(
            MAX(s.average_order_value),
            0
        )::NUMERIC,

        MAX(s.latest_order_date)

    FROM overall_summary AS s;

$$;


--
-- TOC entry 239 (class 1255 OID 71245)
-- Name: get_sale_order_summary(text, date, date, text, text, text, text, text, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_group_by text DEFAULT 'product_type'::text, p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_gender text DEFAULT NULL::text, p_age_group text DEFAULT NULL::text, p_product_type text DEFAULT NULL::text, p_status text DEFAULT 'COMPLETED'::text, p_sort_by text DEFAULT 'total_revenue'::text, p_sort_direction text DEFAULT 'DESC'::text) RETURNS TABLE(group_name text, total_orders bigint, unique_customers bigint, unique_products bigint, total_quantity bigint, total_revenue numeric, average_order_value numeric, latest_order_date timestamp without time zone)
    LANGUAGE plpgsql STABLE
    AS $$
BEGIN

    -- ========================================================
    -- 1. Parameter Validation
    -- ========================================================

    IF p_group_by IS NULL
       OR p_group_by NOT IN (
           'overall',
           'product_type',
           'product',
           'gender',
           'age_group',
           'month',
           'member'
       )
    THEN
        RAISE EXCEPTION
            'Invalid grouping dimension.';
    END IF;


    IF p_start_date IS NOT NULL
       AND p_end_date IS NOT NULL
       AND p_start_date > p_end_date
    THEN
        RAISE EXCEPTION
            'Start date cannot be later than end date.';
    END IF;


    IF p_gender IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.member AS m
           WHERE UPPER(m.gender::TEXT)
               = UPPER(p_gender)
       )
    THEN
        RAISE EXCEPTION
            'Invalid gender filter.';
    END IF;


    IF p_age_group IS NOT NULL
       AND p_age_group NOT IN (
           'Under 18',
           '18-24',
           '25-34',
           '35-44',
           '45-54',
           '55-64',
           '65+',
           'Unknown'
       )
    THEN
        RAISE EXCEPTION
            'Invalid age group.';
    END IF;


    IF p_product_type IS NOT NULL
       AND NOT EXISTS (
           SELECT 1
           FROM public.product AS p
           WHERE LOWER(p.product_type::TEXT)
               = LOWER(p_product_type)
       )
    THEN
        RAISE EXCEPTION
            'Invalid product type.';
    END IF;


    IF p_status IS NULL
       OR UPPER(p_status) NOT IN (
           'COMPLETED',
           'CANCELLED',
           'PACKING',
           'ALL'
       )
    THEN
        RAISE EXCEPTION
            'Invalid order status.';
    END IF;


    IF p_sort_by IS NULL
       OR p_sort_by NOT IN (
           'group_name',
           'total_orders',
           'unique_customers',
           'unique_products',
           'total_quantity',
           'total_revenue',
           'average_order_value',
           'latest_order_date'
       )
    THEN
        RAISE EXCEPTION
            'Invalid sorting field.';
    END IF;


    IF p_sort_direction IS NULL
       OR UPPER(p_sort_direction) NOT IN (
           'ASC',
           'DESC'
       )
    THEN
        RAISE EXCEPTION
            'Invalid sorting direction.';
    END IF;


    -- ========================================================
    -- 2. Join and Prepare Sales Data
    -- ========================================================

    RETURN QUERY

    WITH sales_data AS (

        SELECT

            so.id AS order_id,
            m.id AS member_id,
            p.id AS product_id,

            m.username,
            m.gender,

            p.name AS product_name,
            p.product_type,

            so.order_datetime,
            soi.quantity,

            soi.quantity::NUMERIC
                * p.unit_price AS line_revenue,

            EXTRACT(
                YEAR FROM AGE(
                    so.order_datetime::DATE,
                    m.dob::DATE
                )
            )::INTEGER AS member_age

        FROM public.sale_order AS so

        JOIN public.member AS m
            ON so.member_id = m.id

        JOIN public.sale_order_item AS soi
            ON soi.sale_order_id = so.id

        JOIN public.product AS p
            ON soi.product_id = p.id

        WHERE

            (
                UPPER(p_status) = 'ALL'
                OR so.status::TEXT = UPPER(p_status)
            )

            AND (
                p_start_date IS NULL
                OR so.order_datetime >= p_start_date
            )

            AND (
                p_end_date IS NULL
                OR so.order_datetime
                    < p_end_date + INTERVAL '1 day'
            )

            AND (
                p_gender IS NULL
                OR UPPER(m.gender::TEXT)
                    = UPPER(p_gender)
            )

            AND (
                p_product_type IS NULL
                OR LOWER(p.product_type::TEXT)
                    = LOWER(p_product_type)
            )

    ),


    -- ========================================================
    -- 3. Calculate Age Groups
    -- ========================================================

    classified_data AS (

        SELECT
            sd.*,

            CASE

                WHEN sd.member_age IS NULL
                    OR sd.member_age < 0
                    THEN 'Unknown'

                WHEN sd.member_age < 18
                    THEN 'Under 18'

                WHEN sd.member_age <= 24
                    THEN '18-24'

                WHEN sd.member_age <= 34
                    THEN '25-34'

                WHEN sd.member_age <= 44
                    THEN '35-44'

                WHEN sd.member_age <= 54
                    THEN '45-54'

                WHEN sd.member_age <= 64
                    THEN '55-64'

                ELSE '65+'

            END AS age_category

        FROM sales_data AS sd

    ),


    -- ========================================================
    -- 4. Apply Age Filter and Dynamic Grouping
    -- ========================================================

    grouped_data AS (

        SELECT

            cd.*,

            CASE p_group_by

                WHEN 'overall' THEN
                    'Overall'

                WHEN 'product_type' THEN
                    COALESCE(
                        cd.product_type::TEXT,
                        'Unknown'
                    )

                WHEN 'product' THEN
                    CONCAT(
                        cd.product_name,
                        ' (#',
                        cd.product_id,
                        ')'
                    )

                WHEN 'gender' THEN
                    COALESCE(
                        cd.gender::TEXT,
                        'Unknown'
                    )

                WHEN 'age_group' THEN
                    cd.age_category

                WHEN 'month' THEN
                    TO_CHAR(
                        cd.order_datetime,
                        'YYYY-MM'
                    )

                WHEN 'member' THEN
                    CONCAT(
                        cd.username,
                        ' (#',
                        cd.member_id,
                        ')'
                    )

            END AS dimension_name

        FROM classified_data AS cd

        WHERE

            p_age_group IS NULL

            OR cd.age_category = p_age_group

    ),


    -- ========================================================
    -- 5. Aggregate Sales Metrics
    -- ========================================================

    summary_data AS (

        SELECT

            gd.dimension_name::TEXT AS dimension,

            COUNT(
                DISTINCT gd.order_id
            ) AS order_count,

            COUNT(
                DISTINCT gd.member_id
            ) AS customer_count,

            COUNT(
                DISTINCT gd.product_id
            ) AS product_count,

            SUM(
                gd.quantity
            )::BIGINT AS quantity_sum,

            ROUND(
                SUM(gd.line_revenue)::NUMERIC,
                2
            ) AS revenue_sum,

            ROUND(
                SUM(gd.line_revenue)::NUMERIC
                /
                NULLIF(
                    COUNT(DISTINCT gd.order_id),
                    0
                ),
                2
            ) AS average_value,

            MAX(
                gd.order_datetime
            )::TIMESTAMP AS latest_date

        FROM grouped_data AS gd

        GROUP BY gd.dimension_name

    )


    -- ========================================================
    -- 6. Return and Dynamically Sort Results
    -- ========================================================

    SELECT

        s.dimension,
        s.order_count,
        s.customer_count,
        s.product_count,
        s.quantity_sum,
        s.revenue_sum,
        s.average_value,
        s.latest_date

    FROM summary_data AS s

    ORDER BY

        -- Text sorting

        CASE
            WHEN p_sort_by = 'group_name'
             AND UPPER(p_sort_direction) = 'ASC'
            THEN s.dimension
        END ASC NULLS LAST,

        CASE
            WHEN p_sort_by = 'group_name'
             AND UPPER(p_sort_direction) = 'DESC'
            THEN s.dimension
        END DESC NULLS LAST,


        -- Numeric ascending sorting

        CASE
            WHEN UPPER(p_sort_direction) = 'ASC'
            THEN

                CASE p_sort_by

                    WHEN 'total_orders'
                        THEN s.order_count::NUMERIC

                    WHEN 'unique_customers'
                        THEN s.customer_count::NUMERIC

                    WHEN 'unique_products'
                        THEN s.product_count::NUMERIC

                    WHEN 'total_quantity'
                        THEN s.quantity_sum::NUMERIC

                    WHEN 'total_revenue'
                        THEN s.revenue_sum

                    WHEN 'average_order_value'
                        THEN s.average_value

                END

        END ASC NULLS LAST,


        -- Numeric descending sorting

        CASE
            WHEN UPPER(p_sort_direction) = 'DESC'
            THEN

                CASE p_sort_by

                    WHEN 'total_orders'
                        THEN s.order_count::NUMERIC

                    WHEN 'unique_customers'
                        THEN s.customer_count::NUMERIC

                    WHEN 'unique_products'
                        THEN s.product_count::NUMERIC

                    WHEN 'total_quantity'
                        THEN s.quantity_sum::NUMERIC

                    WHEN 'total_revenue'
                        THEN s.revenue_sum

                    WHEN 'average_order_value'
                        THEN s.average_value

                END

        END DESC NULLS LAST,


        -- Date sorting

        CASE
            WHEN p_sort_by = 'latest_order_date'
             AND UPPER(p_sort_direction) = 'ASC'
            THEN s.latest_date
        END ASC NULLS LAST,

        CASE
            WHEN p_sort_by = 'latest_order_date'
             AND UPPER(p_sort_direction) = 'DESC'
            THEN s.latest_date
        END DESC NULLS LAST,


        -- Deterministic tie-breaker

        s.dimension ASC;

END;
$$;


--
-- TOC entry 249 (class 1255 OID 71239)
-- Name: update_review(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_review(p_member_id integer, p_review_id integer, p_rating integer, p_content text) RETURNS integer
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
    v_review_id INTEGER;

BEGIN

    -- 1. Validate member existence
    IF NOT EXISTS (
        SELECT 1
        FROM public.member AS m
        WHERE m.id = p_member_id
    ) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;


    -- 2. Validate review existence and lock the record
    SELECT r.member_id
    INTO v_owner_id
    FROM public.review AS r
    WHERE r.id = p_review_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Review does not exist.';
    END IF;


    -- 3. Validate review ownership
    IF v_owner_id IS DISTINCT FROM p_member_id THEN
        RAISE EXCEPTION
            'You can only update your own reviews.';
    END IF;


    -- 4. Validate rating range
    IF p_rating IS NULL
       OR p_rating NOT BETWEEN 1 AND 5 THEN
        RAISE EXCEPTION
            'Rating must be between 1 and 5.';
    END IF;


    -- 5. Validate review content
    IF p_content IS NULL
       OR p_content !~ '[^[:space:]]' THEN
        RAISE EXCEPTION
            'Review content cannot be empty.';
    END IF;


    -- 6. Update the existing review
    UPDATE public.review AS r
    SET
        rating = p_rating,
        content = TRIM(p_content),
        updated_at = CURRENT_TIMESTAMP
    WHERE r.id = p_review_id
      AND r.member_id = p_member_id
    RETURNING r.id INTO v_review_id;


    -- 7. Handle unexpected update failure
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Failed to update review.';
    END IF;


    -- 8. Return updated review ID
    RETURN v_review_id;

END;
$$;


--
-- TOC entry 232 (class 1259 OID 63035)
-- Name: comment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.comment (
    id integer NOT NULL,
    review_id integer NOT NULL,
    member_id integer NOT NULL,
    parent_comment_id integer,
    content text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    deleted_at timestamp with time zone,
    CONSTRAINT chk_comment_content CHECK ((char_length(btrim(content)) > 0)),
    CONSTRAINT chk_comment_not_self_parent CHECK ((parent_comment_id <> id))
);


--
-- TOC entry 231 (class 1259 OID 63034)
-- Name: comment_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.comment ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.comment_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 219 (class 1259 OID 62214)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(50) NOT NULL,
    dob date NOT NULL,
    password character varying(255) NOT NULL,
    role integer NOT NULL,
    gender character(1) NOT NULL
);


--
-- TOC entry 220 (class 1259 OID 62224)
-- Name: member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5096 (class 0 OID 0)
-- Dependencies: 220
-- Name: member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_id_seq OWNED BY public.member.id;


--
-- TOC entry 221 (class 1259 OID 62225)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    id integer NOT NULL,
    name character varying(25)
);


--
-- TOC entry 222 (class 1259 OID 62229)
-- Name: member_role_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_role_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5097 (class 0 OID 0)
-- Dependencies: 222
-- Name: member_role_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_role_id_seq OWNED BY public.member_role.id;


--
-- TOC entry 223 (class 1259 OID 62230)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    id integer NOT NULL,
    name character varying(255),
    description text,
    unit_price numeric NOT NULL,
    stock_quantity numeric DEFAULT 0 NOT NULL,
    country character varying(100),
    product_type character varying(50),
    image_url character varying(255) DEFAULT '/images/product.png'::character varying,
    manufactured_on timestamp without time zone
);


--
-- TOC entry 224 (class 1259 OID 62240)
-- Name: product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5098 (class 0 OID 0)
-- Dependencies: 224
-- Name: product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_id_seq OWNED BY public.product.id;


--
-- TOC entry 230 (class 1259 OID 63004)
-- Name: review; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.review (
    id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    content text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_review_content CHECK ((char_length(btrim(content)) > 0)),
    CONSTRAINT chk_review_rating CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 229 (class 1259 OID 63003)
-- Name: review_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

ALTER TABLE public.review ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.review_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);


--
-- TOC entry 225 (class 1259 OID 62241)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    id integer NOT NULL,
    member_id integer,
    order_datetime timestamp without time zone NOT NULL,
    status character varying(10)
);


--
-- TOC entry 226 (class 1259 OID 62246)
-- Name: sale_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5099 (class 0 OID 0)
-- Dependencies: 226
-- Name: sale_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_id_seq OWNED BY public.sale_order.id;


--
-- TOC entry 227 (class 1259 OID 62247)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    id integer NOT NULL,
    sale_order_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity numeric NOT NULL
);


--
-- TOC entry 228 (class 1259 OID 62256)
-- Name: sale_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5100 (class 0 OID 0)
-- Dependencies: 228
-- Name: sale_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_id_seq OWNED BY public.sale_order_item.id;


--
-- TOC entry 4895 (class 2604 OID 62257)
-- Name: member id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN id SET DEFAULT nextval('public.member_id_seq'::regclass);


--
-- TOC entry 4896 (class 2604 OID 62258)
-- Name: member_role id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role ALTER COLUMN id SET DEFAULT nextval('public.member_role_id_seq'::regclass);


--
-- TOC entry 4897 (class 2604 OID 62259)
-- Name: product id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN id SET DEFAULT nextval('public.product_id_seq'::regclass);


--
-- TOC entry 4900 (class 2604 OID 62260)
-- Name: sale_order id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN id SET DEFAULT nextval('public.sale_order_id_seq'::regclass);


--
-- TOC entry 4901 (class 2604 OID 62261)
-- Name: sale_order_item id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN id SET DEFAULT nextval('public.sale_order_item_id_seq'::regclass);


--
-- TOC entry 4929 (class 2606 OID 63049)
-- Name: comment comment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT comment_pkey PRIMARY KEY (id);


--
-- TOC entry 4910 (class 2606 OID 62263)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4912 (class 2606 OID 62265)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (id);


--
-- TOC entry 4916 (class 2606 OID 62267)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (id);


--
-- TOC entry 4914 (class 2606 OID 62269)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4918 (class 2606 OID 62271)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (id);


--
-- TOC entry 4925 (class 2606 OID 63021)
-- Name: review review_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT review_pkey PRIMARY KEY (id);


--
-- TOC entry 4922 (class 2606 OID 62273)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (id);


--
-- TOC entry 4920 (class 2606 OID 62275)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (id);


--
-- TOC entry 4934 (class 2606 OID 63051)
-- Name: comment uq_comment_id_review; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT uq_comment_id_review UNIQUE (id, review_id);


--
-- TOC entry 4927 (class 2606 OID 63023)
-- Name: review uq_review_member_product; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id);


--
-- TOC entry 4930 (class 1259 OID 63069)
-- Name: idx_comment_member; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_member ON public.comment USING btree (member_id);


--
-- TOC entry 4931 (class 1259 OID 63070)
-- Name: idx_comment_parent_review; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_parent_review ON public.comment USING btree (parent_comment_id, review_id);


--
-- TOC entry 4932 (class 1259 OID 63068)
-- Name: idx_comment_review; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_comment_review ON public.comment USING btree (review_id);


--
-- TOC entry 4923 (class 1259 OID 63067)
-- Name: idx_review_product; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_review_product ON public.review USING btree (product_id);


--
-- TOC entry 4941 (class 2606 OID 63057)
-- Name: comment fk_comment_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4942 (class 2606 OID 63076)
-- Name: comment fk_comment_parent; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_parent FOREIGN KEY (parent_comment_id, review_id) REFERENCES public.comment(id, review_id);


--
-- TOC entry 4943 (class 2606 OID 63052)
-- Name: comment fk_comment_review; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.comment
    ADD CONSTRAINT fk_comment_review FOREIGN KEY (review_id) REFERENCES public.review(id) ON DELETE CASCADE;


--
-- TOC entry 4935 (class 2606 OID 62276)
-- Name: member fk_member_role_id; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT fk_member_role_id FOREIGN KEY (role) REFERENCES public.member_role(id);


--
-- TOC entry 4939 (class 2606 OID 63024)
-- Name: review fk_review_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_member FOREIGN KEY (member_id) REFERENCES public.member(id);


--
-- TOC entry 4940 (class 2606 OID 63029)
-- Name: review fk_review_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.review
    ADD CONSTRAINT fk_review_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4937 (class 2606 OID 62281)
-- Name: sale_order_item fk_sale_order_item_product; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_product FOREIGN KEY (product_id) REFERENCES public.product(id);


--
-- TOC entry 4938 (class 2606 OID 62286)
-- Name: sale_order_item fk_sale_order_item_sale_order; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT fk_sale_order_item_sale_order FOREIGN KEY (sale_order_id) REFERENCES public.sale_order(id);


--
-- TOC entry 4936 (class 2606 OID 62291)
-- Name: sale_order fk_sale_order_member; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT fk_sale_order_member FOREIGN KEY (member_id) REFERENCES public.member(id);


-- Completed on 2027-01-01 15:35:42

--
-- PostgreSQL database dump complete
--

\unrestrict jiyHNDdSllBmpjmDR2ZvsRzoshKqBvM1c28Ycfk0Y5GbwdUdSWhOzczFKGjis1k

