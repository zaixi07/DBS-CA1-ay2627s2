let allProducts = [];

document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");

    if (!token) {
        window.location.href = "/auth/login";
        return;
    }

    document.getElementById("navUsername").textContent =
        localStorage.getItem("username") || "User";

    loadProducts();
});

// ============================================================
// API Request Helper
// ============================================================

async function apiRequest(url, options = {}) {
    const response = await fetch(url, {
        ...options,
        headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${localStorage.getItem("token")}`,
            ...options.headers
        }
    });

    const data = await response.json();

    if (!response.ok || !data.success) {
        throw new Error(data.message || "Request failed.");
    }

    return data;
}

// ============================================================
// Safe DOM Helpers
// ============================================================

function createElement(tag, className = "", text = "") {
    const element = document.createElement(tag);

    if (className) {
        element.className = className;
    }

    element.textContent = text;

    return element;
}

function createButton(text, className, handler) {
    const button = createElement("button", className, text);

    button.type = "button";
    button.addEventListener("click", handler);

    return button;
}

function isCurrentMember(memberId) {
    return Number(memberId) ===
        Number(localStorage.getItem("memberId"));
}

// ============================================================
// Load Products
// ============================================================

async function loadProducts() {
    try {
        const data = await apiRequest(
            "/api/product/retrieve/all"
        );

        allProducts = data.products;
        renderProducts(allProducts);

    } catch (error) {
        showError(error.message);
    }
}

// ============================================================
// Render Product Cards
// ============================================================

function renderProducts(products) {
    const grid = document.getElementById("productGrid");
    const countEl = document.getElementById("productCount");

    grid.replaceChildren();

    countEl.textContent =
        `Showing ${products.length} product(s)`;

    if (products.length === 0) {
        grid.append(
            createElement(
                "div",
                "no-results",
                "No products found."
            )
        );
        return;
    }

    products.forEach(product => {
        const card = createElement("div", "product-card");

        const imageWrapper = createElement(
            "div",
            "product-image-wrapper"
        );

        imageWrapper.append(
            createElement(
                "div",
                "product-image-placeholder",
                "🍶"
            ),
            createElement(
                "span",
                "product-type-badge",
                product.productType || "Bottle"
            )
        );

        const body = createElement("div", "product-body");

        body.append(
            createElement(
                "div",
                "product-name",
                product.name
            ),
            createElement(
                "div",
                "product-description",
                product.description ||
                    "No description available."
            ),
            createElement(
                "div",
                "product-country",
                `🌏 Made in ${product.country || "N/A"}`
            )
        );

        const meta = createElement("div", "product-meta");

        const stock = Number(product.stockQuantity);

        const stockClass =
            stock === 0 ? "out" :
            stock < 20 ? "low" : "";

        meta.append(
            createElement(
                "span",
                "product-price",
                `S$${Number(product.unitPrice).toFixed(2)}`
            ),
            createElement(
                "span",
                `product-stock ${stockClass}`,
                stock === 0
                    ? "Out of Stock"
                    : `${stock} in stock`
            )
        );

        body.append(meta);

        const writeButton = createButton(
            "✍️ Write a Review",
            "btn-review",
            () => goToReview(product.id, product.name)
        );

        const viewButton = createButton(
            "View Reviews",
            "btn-view-reviews",
            () => toggleReviews(
                product.id,
                reviewSection,
                viewButton
            )
        );

        const reviewSection = createElement(
            "section",
            "review-section hidden"
        );

        body.append(
            writeButton,
            viewButton,
            reviewSection
        );

        card.append(imageWrapper, body);
        grid.append(card);
    });
}

// ============================================================
// Expand / Collapse Product Reviews
// ============================================================

async function toggleReviews(
    productId,
    section,
    button
) {
    if (!section.classList.contains("hidden")) {
        section.classList.add("hidden");
        button.textContent = "View Reviews";
        return;
    }

    section.classList.remove("hidden");
    button.textContent = "Hide Reviews";

    await loadReviews(productId, section);
}

// ============================================================
// Retrieve Reviews for a Product
// ============================================================

async function loadReviews(productId, section) {
    section.textContent = "Loading reviews...";

    try {
        const data = await apiRequest(
            `/api/product/retrieve/${productId}`
        );

        section.replaceChildren();

        section.append(
            createElement(
                "h3",
                "section-title",
                `Customer Reviews (${data.reviews.length})`
            )
        );

        if (data.reviews.length === 0) {
            section.append(
                createElement(
                    "p",
                    "empty-message",
                    "No reviews yet."
                )
            );
            return;
        }

        data.reviews.forEach(review => {
            section.append(renderReview(review));
        });

    } catch (error) {
        section.textContent = error.message;
    }
}

// ============================================================
// Render Individual Review
// ============================================================

function renderReview(review) {
    const card = createElement("article", "review-card");

    const header = createElement("div", "review-header");

    header.append(
        createElement(
            "strong",
            "review-author",
            review.username
        ),
        createElement(
            "span",
            "review-rating",
            `${"★".repeat(Number(review.rating))}` +
            `${"☆".repeat(5 - Number(review.rating))}`
        )
    );

    const content = createElement(
        "p",
        "review-content",
        review.content
    );

    const commentTitle = createElement(
        "h4",
        "comment-title",
        `Comments (${review.commentCount || 0})`
    );

    const commentList = createElement(
        "div",
        "comment-list"
    );

    const message = createElement(
        "div",
        "comment-message"
    );

    const refreshComments = () => loadComments(
        review,
        commentList,
        commentTitle
    );

    card.append(
        header,
        content,
        commentTitle,
        commentList,
        message
    );

    // Review authors cannot create top-level comments.
    if (!isCurrentMember(review.memberId)) {
        card.append(
            createCommentForm(
                review.reviewId,
                null,
                refreshComments,
                message
            )
        );
    } else {
        card.append(
            createElement(
                "p",
                "comment-hint",
                "You can reply to comments from other members."
            )
        );
    }

    refreshComments();

    return card;
}

// ============================================================
// Retrieve Comments
// ============================================================

async function loadComments(review, container, title) {
    container.textContent = "Loading comments...";

    try {
        const data = await apiRequest(
            `/api/comments/review/${review.reviewId}`
        );

        container.replaceChildren();

        title.textContent = `Comments (${data.data.length})`;

        if (data.data.length === 0) {
            container.append(
                createElement(
                    "p",
                    "empty-message",
                    "No comments yet."
                )
            );
            return;
        }

        const refresh = () =>
            loadComments(review, container, title);

        data.data.forEach(comment => {
            container.append(
                renderComment(comment, review, refresh)
            );
        });

    } catch (error) {
        container.textContent = error.message;
    }
}

// ============================================================
// Render Hierarchical Comments
// ============================================================

function renderComment(comment, review, refresh) {
    const card = createElement("div", "comment-card");

    const depth = Number(comment.depth) || 0;

    // Limit visual indentation to preserve readability.
    card.style.marginLeft =
        `${Math.min(depth, 4) * 12}px`;

    const header = createElement("div", "comment-header");

    header.append(
        createElement(
            "strong",
            "comment-author",
            comment.username
        )
    );

    if (Number(comment.memberId) === Number(review.memberId)) {
        header.append(
            createElement(
                "span",
                "author-badge",
                "Author"
            )
        );
    }

    if (depth > 0) {
        header.append(
            createElement(
                "span",
                "reply-depth",
                `Reply · Level ${depth}`
            )
        );
    }

    const content = createElement(
        "p",
        "comment-content",
        comment.content
    );

    const actions = createElement(
        "div",
        "comment-actions"
    );

    const replyContainer = createElement(
        "div",
        "reply-container"
    );

    const message = createElement(
        "div",
        "comment-message"
    );

    const currentUserIsAuthor =
        isCurrentMember(review.memberId);

    const currentUserOwnsComment =
        isCurrentMember(comment.memberId);

    // Authors can only reply to comments by other members.
    if (!(currentUserIsAuthor && currentUserOwnsComment)) {
        const replyButton = createButton(
            "Reply",
            "btn-reply",
            () => {
                if (replyContainer.childElementCount > 0) {
                    replyContainer.replaceChildren();
                    return;
                }

                replyContainer.append(
                    createCommentForm(
                        review.reviewId,
                        comment.commentId,
                        refresh,
                        message
                    )
                );
            }
        );

        actions.append(replyButton);
    }

    // Only show Delete for comments owned by the user.
    if (currentUserOwnsComment) {
        actions.append(
            createButton(
                "Delete",
                "btn-delete-comment",
                async () => {
                    await deleteComment(
                        comment.commentId,
                        refresh,
                        message
                    );
                }
            )
        );
    }

    card.append(
        header,
        content,
        actions,
        replyContainer,
        message
    );

    return card;
}

// ============================================================
// Comment / Reply Form
// ============================================================

function createCommentForm(
    reviewId,
    parentCommentId,
    refresh,
    message
) {
    const form = createElement("form", "comment-form");

    const textarea = createElement(
        "textarea",
        "comment-input"
    );

    textarea.placeholder = parentCommentId === null
        ? "Write a comment..."
        : "Write a reply...";

    textarea.setAttribute(
        "aria-label",
        textarea.placeholder
    );

    textarea.rows = 3;

    const submit = createElement(
        "button",
        "btn-post-comment",
        parentCommentId === null
            ? "Post Comment"
            : "Post Reply"
    );

    submit.type = "submit";

    form.append(textarea, submit);

    form.addEventListener("submit", async event => {
        event.preventDefault();

        submit.disabled = true;
        message.textContent = "";

        try {
            await createComment(
                reviewId,
                textarea.value,
                parentCommentId
            );

            textarea.value = "";

            message.textContent =
                "Comment posted successfully.";

            message.className =
                "comment-message success";

            await refresh();

        } catch (error) {
            message.textContent = error.message;
            message.className = "comment-message error";

        } finally {
            submit.disabled = false;
        }
    });

    return form;
}

// ============================================================
// Create Comment API
// ============================================================

async function createComment(
    reviewId,
    content,
    parentCommentId = null
) {
    return apiRequest("/api/comments", {
        method: "POST",
        body: JSON.stringify({
            reviewId,
            content,
            parentCommentId
        })
    });
}

// ============================================================
// Delete Comment API
// ============================================================

async function deleteComment(
    commentId,
    refresh,
    message
) {
    const confirmed = window.confirm(
        "Delete this comment? Existing replies will be preserved."
    );

    if (!confirmed) {
        return;
    }

    try {
        await apiRequest(
            `/api/comments/${commentId}`,
            { method: "DELETE" }
        );

        await refresh();

    } catch (error) {
        message.textContent = error.message;
        message.className = "comment-message error";
    }
}

// ============================================================
// Product Search, Filter and Sorting
// ============================================================

function filterProducts() {
    const search = document
        .getElementById("searchInput")
        .value.toLowerCase();

    const category = document
        .getElementById("categoryFilter")
        .value;

    const sort = document
        .getElementById("sortFilter")
        .value;

    let filtered = allProducts.filter(product => {
        const matchSearch =
            product.name.toLowerCase().includes(search) ||
            (product.description || "")
                .toLowerCase().includes(search);

        const matchCategory =
            !category || product.productType === category;

        return matchSearch && matchCategory;
    });

    if (sort === "price-asc") {
        filtered.sort((a, b) => a.unitPrice - b.unitPrice);

    } else if (sort === "price-desc") {
        filtered.sort((a, b) => b.unitPrice - a.unitPrice);

    } else if (sort === "name-asc") {
        filtered.sort((a, b) =>
            a.name.localeCompare(b.name)
        );
    }

    renderProducts(filtered);
}

// ============================================================
// Navigation
// ============================================================

function goToReview(productId, productName) {
    localStorage.setItem("selectedProductId", productId);
    localStorage.setItem("selectedProductName", productName);

    window.location.href = "/review/create";
}

function logout() {
    localStorage.clear();
    window.location.href = "/auth/login";
}

function showError(message) {
    const element = document.getElementById("message");

    element.textContent = message;
    element.className = "message error";
}