// ============================================================
// Display Registration Message
// ============================================================

function showMessage(msg, type) {
    const el = document.getElementById("message");

    el.textContent = msg;
    el.className = "message " + type;
}

// ============================================================
// Handle Registration Form Submission
// ============================================================

document.getElementById("registerForm")
    .addEventListener("submit", async function (e) {

        e.preventDefault();

        const username = document.getElementById("username").value.trim();
        const email = document.getElementById("email").value.trim();
        const dob = document.getElementById("dob").value;
        const gender = document.getElementById("gender").value;
        const password = document.getElementById("password").value;
        const btn = document.getElementById("registerBtn");

        // Validate required fields
        if (!username || !email || !dob || !gender || !password) {

            showMessage("All fields are required.", "error");
            return;
        }

        // Validate email format
        const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

        if (!emailPattern.test(email)) {

            showMessage("Please enter a valid email address.", "error");
            return;
        }

        // Validate date of birth
        const birthDate = new Date(dob + "T00:00:00");
        const today = new Date();

        today.setHours(0, 0, 0, 0);

        if (
            Number.isNaN(birthDate.getTime()) ||
            birthDate >= today
        ) {
            showMessage("Please enter a valid date of birth.", "error");
            return;
        }

        // Validate minimum password length
        if (password.length < 8) {

            showMessage(
                "Password must be at least 8 characters.",
                "error"
            );

            return;
        }

        // Validate bcrypt password byte limit
        const passwordBytes = new TextEncoder()
            .encode(password).length;

        if (passwordBytes > 72) {

            showMessage(
                "Password must not exceed 72 bytes.",
                "error"
            );

            return;
        }

        // Prevent duplicate form submission
        btn.disabled = true;
        btn.textContent = "Registering...";

        let registrationSuccessful = false;

        try {

            const response = await fetch("/api/auth/register", {
                method: "POST",

                headers: {
                    "Content-Type": "application/json"
                },

                body: JSON.stringify({
                    username,
                    email,
                    dob,
                    password,
                    gender
                })
            });

            const data = await response.json();

            // Handle successful registration
            if (response.ok && data.success) {

                registrationSuccessful = true;

                showMessage(
                    "Account created successfully! Redirecting to login...",
                    "success"
                );

                // Clear registration form
                document.getElementById("registerForm").reset();

                setTimeout(function () {
                    window.location.href = "/auth/login";
                }, 2000);

            } else {

                // Display backend validation message
                showMessage(
                    data.message ||
                    "Registration failed. Please try again.",
                    "error"
                );
            }

        } catch (error) {

            // Avoid logging personal information
            console.error("Registration request failed.");

            showMessage(
                "Unable to complete registration. Please try again.",
                "error"
            );

        } finally {

            // Re-enable submission only if registration failed
            if (!registrationSuccessful) {

                btn.disabled = false;
                btn.textContent = "Register";
            }
        }
    });