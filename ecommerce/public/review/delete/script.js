document.addEventListener("DOMContentLoaded", async () => {
    const token = localStorage.getItem("token");

    if (!token) {
        window.location.href = "/auth/login";
        return;
    }

    document.getElementById("navUsername").textContent =
        localStorage.getItem("username") || "User";

    const params = new URLSearchParams(window.location.search);
    const reviewId = Number(params.get("id"));

    const message = document.getElementById("message");
    const section = document.getElementById("deleteSection");
    const confirmDelete = document.getElementById("confirmDelete");
    const deleteBtn = document.getElementById("deleteBtn");

    if (!Number.isSafeInteger(reviewId) || reviewId <= 0) {
        showMessage(message, "Please select a valid review.", "error");
        return;
    }

    // Retrieve review details before deletion
    try {
        showMessage(message, "Loading review...", "");

        const response = await fetch("/api/reviews", {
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

        const review = data.data.find(
            item => Number(item.reviewId) === reviewId
        );

        if (!review) {
            throw new Error(
                "Review not found or you do not own this review."
            );
        }

        document.getElementById("productName").textContent =
            review.productName;

        document.getElementById("reviewId").textContent =
            `Review #${review.reviewId}`;

        document.getElementById("rating").textContent =
            `Rating: ${review.rating}/5`;

        document.getElementById("content").textContent =
            review.content;

        document.getElementById("commentCount").textContent =
            `${review.commentCount ?? 0} associated comment(s)`;

        showMessage(message, "", "");
        section.hidden = false;

    } catch (error) {
        showMessage(message, error.message, "error");
        return;
    }

    // Require explicit confirmation
    confirmDelete.addEventListener("change", () => {
        deleteBtn.disabled = !confirmDelete.checked;
    });

    // Delete the selected review
    deleteBtn.addEventListener("click", async () => {
        if (!confirmDelete.checked) {
            return;
        }

        deleteBtn.disabled = true;
        confirmDelete.disabled = true;
        deleteBtn.textContent = "Deleting...";

        try {
            const response = await fetch(
                `/api/reviews/${reviewId}`,
                {
                    method: "DELETE",
                    headers: {
                        "Authorization": `Bearer ${token}`
                    }
                }
            );

            const data = await response.json();

            if (!response.ok || !data.success) {
                throw new Error(
                    data.message || "Failed to delete review."
                );
            }

            section.hidden = true;

            showMessage(
                message,
                data.message || "Review deleted successfully.",
                "success"
            );

            setTimeout(() => {
                window.location.href = "/review/retrieve/all";
            }, 1000);

        } catch (error) {
            showMessage(message, error.message, "error");

            confirmDelete.disabled = false;
            deleteBtn.disabled = !confirmDelete.checked;
            deleteBtn.textContent = "Delete Review";
        }
    });
});

function showMessage(element, message, type) {
    element.textContent = message;
    element.className = `message ${type}`;
}