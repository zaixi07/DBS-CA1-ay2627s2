const { Pool } = require("pg");

// ============================================================
// PostgreSQL Connection Pool
// ============================================================

const pool = new Pool({

    host: process.env.DB_HOST,

    port: process.env.DB_PORT,

    user: process.env.DB_USER,

    password: process.env.DB_PASSWORD,

    database: process.env.DB_NAME

});

// ============================================================
// Field Name Conversion
// ============================================================

const toCamelCase = str =>
    str.replace(
        /_([a-z])/g,
        (_, letter) => letter.toUpperCase()
    );

const transformKeys = value => {

    if (value === null || value === undefined) {
        return value;
    }

    // Preserve PostgreSQL date and binary values.

    if (
        value instanceof Date ||
        Buffer.isBuffer(value)
    ) {
        return value;
    }

    if (Array.isArray(value)) {
        return value.map(transformKeys);
    }

    // Transform plain objects only.

    if (
        typeof value === "object" &&
        (
            Object.getPrototypeOf(value) === Object.prototype ||
            Object.getPrototypeOf(value) === null
        )
    ) {

        return Object.fromEntries(

            Object.entries(value).map(

                ([key, item]) => [

                    toCamelCase(key),

                    transformKeys(item)

                ]

            )

        );

    }

    return value;

};

// ============================================================
// Database Query Helper
// ============================================================

const query = async (text, params = []) => {

    if (process.env.NODE_ENV !== "production") {

        console.log(
            "Executing query:",
            typeof text === "object" ? text.text : text
        );

    }

    const result = await pool.query(text, params);

    result.rows = transformKeys(result.rows);

    return result;

};

// ============================================================
// Connection Error Handling
// ============================================================

pool.on("error", error => {

    console.error(
        "Unexpected database connection error:",
        error.code || error.name
    );

});

module.exports = {
    query
};