require("dotenv").config();
const express = require("express");
const path = require("path");

const authRoutes = require("./routes/auth");
const productRoutes = require("./routes/products");
const reviewRoutes = require('./routes/reviews');
const commentRoutes = require("./routes/comments");
const adminRoutes = require("./routes/admin");

const app = express();
app.disable("x-powered-by");

app.use(express.json({
    limit: "100kb"
}));

app.use(express.urlencoded({
    extended: true,
    limit: "100kb"
}));
app.use(express.static(path.join(__dirname, "public")));

// API Routes
app.use("/api/auth", authRoutes);
app.use("/api/product", productRoutes);
app.use("/api/reviews", reviewRoutes);
app.use("/api/comments", commentRoutes);
app.use("/api/admin", adminRoutes);

// Serve HTML pages
app.get("/", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "auth", "login", "index.html"));
});
app.get("/auth/login", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "auth", "login", "index.html"));
});
app.get("/auth/register", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "auth", "register", "index.html"));
});
app.get("/product/retrieve", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "product", "retrieve", "index.html"));
});
app.get("/review/create", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "review", "create", "index.html"));
});
app.get("/review/retrieve/all", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "review", "retrieve", "all", "index.html"));
});
app.get("/review/update", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "review", "update", "index.html"));
});
app.get("/review/delete", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "review", "delete", "index.html"));
});
app.get("/admin/dashboard/salesOrderSummary", (req, res) => {
  res.sendFile(path.join(__dirname, "public", "admin", "dashboard", "salesOrderSummary", "index.html"));
});

// ============================================================
// API Not Found Handler
// ============================================================

app.use("/api", (req, res) => {

    res.status(404).json({
        success: false,
        message: "API endpoint not found."
    });

});

// ============================================================
// Global Error Handling Middleware
// ============================================================

app.use((err, req, res, next) => {

    if (res.headersSent) {
        return next(err);
    }

    if (err.type === "entity.parse.failed") {

        return res.status(400).json({
            success: false,
            message: "Invalid JSON request body."
        });

    }

    if (err.type === "entity.too.large") {

        return res.status(413).json({
            success: false,
            message: "Request body is too large."
        });

    }

    console.error(
        "Unhandled application error:",
        err.code || err.name
    );

    return res.status(500).json({
        success: false,
        message: "An unexpected server error occurred."
    });

});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
});