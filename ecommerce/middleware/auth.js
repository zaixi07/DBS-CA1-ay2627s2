const jwt = require("jsonwebtoken");
const { query } = require("../config/database");

// ============================================================
// Authentication Middleware
// ============================================================

const verifyToken = (req, res, next) => {

    const authHeader = req.headers.authorization;

    if (!authHeader) {
        return res.status(401).json({
            success: false,
            message: "Access denied. No token provided."
        });
    }

    const match = /^Bearer\s+(\S+)$/i.exec(authHeader);

    if (!match) {
        return res.status(401).json({
            success: false,
            message: "Invalid authorization header."
        });
    }

    const token = match[1];

    try {

        const decoded = jwt.verify(
            token,
            process.env.JWT_SECRET,
            {
                algorithms: ["HS256"]
            }
        );

        if (
            !decoded ||
            typeof decoded !== "object" ||
            !Number.isInteger(decoded.id) ||
            decoded.id <= 0 ||
            typeof decoded.username !== "string" ||
            ![1, 2].includes(decoded.role) ||
            !Number.isFinite(decoded.exp)
        ) {
            return res.status(401).json({
                success: false,
                message: "Invalid token payload."
            });
        }

        req.user = {
            id: decoded.id,
            username: decoded.username,
            role: decoded.role
        };

        next();

    } catch (error) {

        return res.status(401).json({
            success: false,
            message: "Invalid or expired token."
        });

    }

};

// ============================================================
// Administrator Authorization Middleware
// ============================================================

const verifyAdmin = async (req, res, next) => {

    if (!req.user || req.user.role !== 1) {

        return res.status(403).json({
            success: false,
            message: "Access denied. Admins only."
        });

    }

    try {

        const result = await query(
            `
            SELECT id, role
            FROM public.member
            WHERE id = $1
            `,
            [req.user.id]
        );

        const member = result.rows[0];

        if (!member || member.role !== 1) {

            return res.status(403).json({
                success: false,
                message: "Access denied. Admins only."
            });

        }

        next();

    } catch (error) {

        console.error(
            "Administrator verification failed:",
            error.code || error.name
        );

        return res.status(500).json({
            success: false,
            message: "Unable to verify administrator access."
        });

    }

};

module.exports = {
    verifyToken,
    verifyAdmin
};