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

    const form = document.getElementById("reviewForm");
    const message = document.getElementById("message");
    const submitBtn = document.getElementById("submitBtn");

    if (!Number.isSafeInteger(reviewId) || reviewId <= 0) {
        showMessage(message, "Please select a valid review.", "error");
        return;
    }

    // Retrieve the existing review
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

        document.getElementById("reviewId").value =
            review.reviewId;

        document.getElementById("productName").value =
            review.productName;

        document.getElementById("rating").value =
            review.rating;

        document.getElementById("content").value =
            review.content;

        showMessage(message, "", "");
        form.hidden = false;

    } catch (error) {
        showMessage(message, error.message, "error");
        return;
    }

    // Submit the updated review
    form.addEventListener("submit", async event => {
        event.preventDefault();

        const rating = Number(
            document.getElementById("rating").value
        );

        const content =
            document.getElementById("content").value;

        submitBtn.disabled = true;
        submitBtn.textContent = "Saving...";

        try {
            const response = await fetch(
                `/api/reviews/${reviewId}`,
                {
                    method: "PUT",
                    headers: {
                        "Content-Type": "application/json",
                        "Authorization": `Bearer ${token}`
                    },
                    body: JSON.stringify({
                        rating,
                        content
                    })
                }
            );

            const data = await response.json();

            if (!response.ok || !data.success) {
                throw new Error(
                    data.message || "Failed to update review."
                );
            }

            showMessage(
                message,
                data.message || "Review updated successfully.",
                "success"
            );

            setTimeout(() => {
                window.location.href = "/review/retrieve/all";
            }, 1000);

        } catch (error) {
            showMessage(message, error.message, "error");
            submitBtn.disabled = false;
            submitBtn.textContent = "Save Changes";
        }
    });
});

function showMessage(element, message, type) {
    element.textContent = message;
    element.className = `message ${type}`;
}