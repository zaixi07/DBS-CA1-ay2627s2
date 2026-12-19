document.addEventListener("DOMContentLoaded", async () => {
    const token = localStorage.getItem("token");

    if (!token) {
        window.location.href = "/auth/login";
        return;
    }

    document.getElementById("navUsername").textContent =
        localStorage.getItem("username") || "User";

    await loadReviews(token);
});

async function loadReviews(token) {
    const message = document.getElementById("message");
    const reviewList = document.getElementById("reviewList");
    const reviewCount = document.getElementById("reviewCount");

    reviewList.replaceChildren();
    message.textContent = "Loading reviews...";
    message.className = "message";
    reviewCount.textContent = "";

    try {
        const response = await fetch("/api/reviews", {
            method: "GET",
            headers: {
                "Authorization": `Bearer ${token}`
            }
        });

        const data = await response.json();

        if (!response.ok || !data.success) {
            throw new Error(
                data.message || "Failed to retrieve reviews."
            );
        }

        const reviews = data.data;

        message.textContent = "";

        reviewCount.textContent =
            `${reviews.length} review(s) found`;

        if (reviews.length === 0) {
            message.textContent =
                "You have not submitted any reviews yet.";

            message.className = "message empty";
            return;
        }

        reviews.forEach(review => {
            reviewList.appendChild(createReviewCard(review));
        });

    } catch (error) {
        message.textContent = error.message;
        message.className = "message error";
    }
}

function createReviewCard(review) {
    const card = document.createElement("article");
    card.className = "review-card";

    const header = document.createElement("div");
    header.className = "review-header";

    const productName = document.createElement("h2");
    productName.textContent =
        review.productName || `Product #${review.productId}`;

    const reviewId = document.createElement("span");
    reviewId.className = "review-id";
    reviewId.textContent = `Review #${review.reviewId}`;

    header.append(productName, reviewId);

    const rating = document.createElement("div");
    rating.className = "rating";

    const ratingValue = Number(review.rating);

    rating.textContent =
        Number.isInteger(ratingValue) &&
        ratingValue >= 1 &&
        ratingValue <= 5
            ? "★".repeat(ratingValue) +
              "☆".repeat(5 - ratingValue) +
              ` (${ratingValue}/5)`
            : "Rating unavailable";

    const content = document.createElement("p");
    content.className = "review-content";
    content.textContent = review.content;

    const footer = document.createElement("div");
    footer.className = "review-footer";

    const author = document.createElement("span");
    author.textContent =
        `By ${review.username || "User"}`;

    const commentCount = document.createElement("span");
    commentCount.textContent =
        `${review.commentCount ?? 0} comment(s)`;

    footer.append(author, commentCount);

     // Review action buttons
    const actions = document.createElement("div");
    actions.className = "review-actions";

    const editLink = document.createElement("a");
    editLink.className = "edit-link";
    editLink.textContent = "Edit Review";
    editLink.href =
     `/review/update?id=${encodeURIComponent(review.reviewId)}`;

    const deleteLink = document.createElement("a");
    deleteLink.className = "delete-link";
    deleteLink.textContent = "Delete Review";
    deleteLink.href =
        `/review/delete?id=${encodeURIComponent(review.reviewId)}`;

    actions.append(editLink, deleteLink);

    card.append(header, rating, content, footer, actions);

    return card;
}