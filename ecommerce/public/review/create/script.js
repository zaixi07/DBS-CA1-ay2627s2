document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");

    if (!token) {
        window.location.href = "/auth/login";
        return;
    }

    document.getElementById("navUsername").textContent =
        localStorage.getItem("username") || "User";

    const form = document.getElementById("reviewForm");
    const message = document.getElementById("message");
    const submitBtn = document.getElementById("submitBtn");

    // Support product ID passed through the URL
    const params = new URLSearchParams(window.location.search);

    if (params.has("product_id")) {
        document.getElementById("productId").value =
            params.get("product_id");
    }

    form.addEventListener("submit", async (event) => {
        event.preventDefault();

        const productId = Number(
            document.getElementById("productId").value
        );

        const rating = Number(
            document.getElementById("rating").value
        );

        const content =
            document.getElementById("content").value;

        submitBtn.disabled = true;
        submitBtn.textContent = "Submitting...";

        showMessage(message, "", "");

        try {
            const response = await fetch("/api/reviews", {
                method: "POST",
                headers: {
                    "Content-Type": "application/json",
                    "Authorization": `Bearer ${token}`
                },
                body: JSON.stringify({
                    product_id: productId,
                    rating: rating,
                    content: content
                })
            });

            const data = await response.json();

            if (!response.ok || !data.success) {
                throw new Error(
                    data.message || "Failed to create review."
                );
            }

            showMessage(
                message,
                data.message || "Review created successfully.",
                "success"
            );

            form.reset();

        } catch (error) {
            showMessage(message, error.message, "error");

        } finally {
            submitBtn.disabled = false;
            submitBtn.textContent = "Submit Review";
        }
    });
});

function showMessage(element, message, type) {
    element.textContent = message;
    element.className = `message ${type}`;
}