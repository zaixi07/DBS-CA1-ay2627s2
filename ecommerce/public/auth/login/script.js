// ============================================================
// Display Login Message
// ============================================================

function showMessage(el, msg, type) {

    el.textContent = msg;
    el.className = `message ${type}`;
}

// ============================================================
// Handle Login Form Submission
// ============================================================

document.getElementById("loginForm")
    .addEventListener("submit", async (e) => {

        e.preventDefault();

        const username = document.getElementById("username").value.trim();
        const password = document.getElementById("password").value;
        const msgEl = document.getElementById("message");
        const submitBtn = e.target.querySelector("button[type='submit']");

        // Validate required fields
        if (!username || !password) {

            showMessage(
                msgEl,
                "Please enter both username and password.",
                "error"
            );

            return;
        }

        // Validate bcrypt password byte limit
        const passwordBytes = new TextEncoder()
            .encode(password).length;

        if (passwordBytes > 72) {

            showMessage(
                msgEl,
                "Password must not exceed 72 bytes.",
                "error"
            );

            return;
        }

        // Prevent duplicate form submission
        submitBtn.disabled = true;
        submitBtn.textContent = "Logging in...";

        let loginSuccessful = false;

        try {

            const res = await fetch("/api/auth/login", {
                method: "POST",

                headers: {
                    "Content-Type": "application/json"
                },

                body: JSON.stringify({
                    username,
                    password
                })
            });

            const data = await res.json();

            // Handle unsuccessful login
            if (!res.ok || !data.success) {

                showMessage(
                    msgEl,
                    data.message ||
                    "Login failed. Please try again.",
                    "error"
                );

                return;
            }

            // Validate authentication response
            const role = Number(data.member?.role);
            const memberId = Number(data.member?.id);

            if (
                typeof data.token !== "string" ||
                !data.token ||
                !Number.isSafeInteger(memberId) ||
                memberId <= 0 ||
                typeof data.member?.username !== "string" ||
                ![1, 2].includes(role)
            ) {

                showMessage(
                    msgEl,
                    "Invalid authentication response.",
                    "error"
                );

                return;
            }

            // Store authentication information
            localStorage.setItem("token", data.token);
            localStorage.setItem("memberId", memberId);
            localStorage.setItem("username", data.member.username);
            localStorage.setItem("role", role);

            loginSuccessful = true;

            // Clear password field after successful login
            document.getElementById("password").value = "";

            showMessage(
                msgEl,
                "Login successful! Redirecting...",
                "success"
            );

            // Redirect according to member role
            setTimeout(() => {

                if (role === 1) {

                    window.location.href =
                        "/admin/dashboard/salesOrderSummary";

                } else {

                    window.location.href =
                        "/product/retrieve";
                }

            }, 1000);

        } catch (error) {

            // Avoid logging sensitive authentication information
            console.error("Login request failed.");

            showMessage(
                msgEl,
                "Unable to complete login. Please try again.",
                "error"
            );

        } finally {

            // Re-enable submission only if login failed
            if (!loginSuccessful) {

                submitBtn.disabled = false;
                submitBtn.textContent = "Login";
            }
        }
    });