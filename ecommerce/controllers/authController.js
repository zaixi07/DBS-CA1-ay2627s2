const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const authModel = require("../models/authModel");

// ============================================================
// Validation Helpers
// ============================================================

const isNonEmptyString = value =>
    typeof value === "string" &&
    value.trim().length > 0;

const isValidEmail = email =>
    /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email);

const isValidDate = value => {

    if (
        typeof value !== "string" ||
        !/^\d{4}-\d{2}-\d{2}$/.test(value)
    ) {
        return false;
    }

    const date = new Date(value);

    if (Number.isNaN(date.getTime())) {
        return false;
    }

    return (
        date.toISOString().slice(0, 10) === value &&
        date <= new Date()
    );

};

// ============================================================
// Login
// ============================================================

const login = async (req, res) => {

    try {

        const { username, password } = req.body || {};

        if (
            !isNonEmptyString(username) ||
            !isNonEmptyString(password)
        ) {

            return res.status(400).json({
                success: false,
                message: "Username and password are required."
            });

        }

        if (Buffer.byteLength(password, "utf8") > 72) {

            return res.status(400).json({
                success: false,
                message: "Invalid password length."
            });

        }

        const member = await authModel.findByUsername(
            username.trim()
        );

        if (!member) {

            return res.status(401).json({
                success: false,
                message: "Invalid username or password."
            });

        }

        const isMatch = await bcrypt.compare(
            password,
            member.password
        );

        if (!isMatch) {

            return res.status(401).json({
                success: false,
                message: "Invalid username or password."
            });

        }

        const token = jwt.sign(

            {
                id: member.id,
                username: member.username,
                role: member.role
            },

            process.env.JWT_SECRET,

            {
                algorithm: "HS256",
                expiresIn: process.env.JWT_EXPIRES_IN
            }

        );

        return res.status(200).json({

            success: true,

            token,

            member: {
                id: member.id,
                username: member.username,
                role: member.role
            }

        });

    } catch (error) {

        console.error(
            "Login failed:",
            error.code || error.name
        );

        return res.status(500).json({
            success: false,
            message: "Server error."
        });

    }

};

// ============================================================
// Registration
// ============================================================

const register = async (req, res) => {

    try {

        const {
            username,
            email,
            dob,
            password,
            gender
        } = req.body || {};

        if (
            ![username, email, dob, password, gender]
                .every(isNonEmptyString)
        ) {

            return res.status(400).json({
                success: false,
                message: "All fields are required."
            });

        }

        const cleanUsername = username.trim();
        const cleanEmail = email.trim();

        if (!isValidEmail(cleanEmail)) {

            return res.status(400).json({
                success: false,
                message: "Invalid email address."
            });

        }

        if (!isValidDate(dob)) {

            return res.status(400).json({
                success: false,
                message: "Invalid date of birth."
            });

        }

        if (
            password.length < 8 ||
            Buffer.byteLength(password, "utf8") > 72
        ) {

            return res.status(400).json({
                success: false,
                message:
                    "Password must contain at least 8 characters " +
                    "and must not exceed 72 bytes."
            });

        }

        const existing = await authModel.findByUsername(
            cleanUsername
        );

        if (existing) {

            return res.status(409).json({
                success: false,
                message: "Username already exists."
            });

        }

        const hashedPassword = await bcrypt.hash(
            password,
            10
        );

        const member = await authModel.createMember(
            cleanUsername,
            cleanEmail,
            dob,
            hashedPassword,
            gender.trim()
        );

        return res.status(201).json({
            success: true,
            message: "Registration successful.",
            member
        });

    } catch (error) {

        // PostgreSQL unique constraint violation
        if (error.code === "23505") {

            return res.status(409).json({
                success: false,
                message: "Username or email already exists."
            });

        }

        // PostgreSQL data validation errors
        if ([
            "22001",
            "22007",
            "22008",
            "22P02",
            "23502",
            "23514"
        ].includes(error.code)) {

            return res.status(400).json({
                success: false,
                message: "Invalid registration data."
            });

        }

        console.error(
            "Registration failed:",
            error.code || error.name
        );

        return res.status(500).json({
            success: false,
            message: "Server error."
        });

    }

};

module.exports = {
    login,
    register
};