-- ============================================================
-- DBS CA1 - Ecommerce Database
-- File: 01_review_comment_schema.sql
-- Description: Review and hierarchical comment schema
-- ============================================================

BEGIN;

-- ============================================================
-- 1. Review Table
-- ============================================================

CREATE TABLE public.review (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    member_id INTEGER NOT NULL,
    product_id INTEGER NOT NULL,

    rating INTEGER NOT NULL,
    content TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT fk_review_member
        FOREIGN KEY (member_id)
        REFERENCES public.member(id),

    CONSTRAINT fk_review_product
        FOREIGN KEY (product_id)
        REFERENCES public.product(id),

    CONSTRAINT chk_review_rating
        CHECK (rating BETWEEN 1 AND 5),

    CONSTRAINT chk_review_content
        CHECK (CHAR_LENGTH(BTRIM(content)) > 0),

    CONSTRAINT uq_review_member_product
        UNIQUE (member_id, product_id)
);


-- ============================================================
-- 2. Comment Table
-- ============================================================

CREATE TABLE public.comment (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    review_id INTEGER NOT NULL,
    member_id INTEGER NOT NULL,
    parent_comment_id INTEGER,

    content TEXT NOT NULL,

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at TIMESTAMPTZ DEFAULT NULL,

    CONSTRAINT fk_comment_review
        FOREIGN KEY (review_id)
        REFERENCES public.review(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_comment_member
        FOREIGN KEY (member_id)
        REFERENCES public.member(id),

    CONSTRAINT uq_comment_id_review
        UNIQUE (id, review_id),

    CONSTRAINT fk_comment_parent
        FOREIGN KEY (parent_comment_id, review_id)
        REFERENCES public.comment(id, review_id)
        ON DELETE NO ACTION,

    CONSTRAINT chk_comment_content
        CHECK (CHAR_LENGTH(BTRIM(content)) > 0),

    CONSTRAINT chk_comment_not_self_parent
        CHECK (parent_comment_id <> id)
);


-- ============================================================
-- 3. Review Indexes
-- ============================================================

CREATE INDEX idx_review_product
ON public.review(product_id);


-- ============================================================
-- 4. Comment Indexes
-- ============================================================

CREATE INDEX idx_comment_review
ON public.comment(review_id);

CREATE INDEX idx_comment_member
ON public.comment(member_id);

CREATE INDEX idx_comment_parent_review
ON public.comment(parent_comment_id, review_id);


COMMIT;