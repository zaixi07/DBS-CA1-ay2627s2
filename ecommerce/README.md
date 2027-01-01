
# HydroMax Shop

ST0525 Database Systems — CA1

## Project Overview

HydroMax Shop is an e-commerce application developed using
Node.js, Express and PostgreSQL.

The project extends the existing e-commerce system with
product review management, hierarchical comments and an
administrative sales analytics dashboard.

## Key Features

### Review Management

- Create reviews for products from completed orders.
- Retrieve, update and delete personal reviews.
- Validate ratings, content and review ownership.
- Prevent duplicate reviews.
- Automatically delete associated comments when a review is deleted.

### Comment Management

- Create direct comments and nested replies.
- Retrieve hierarchical discussions using recursive SQL queries.
- Enforce comment ownership and review author restrictions.
- Preserve child comments when a parent comment is deleted.

### Sales Analytics Dashboard

- Administrator-only access.
- Dynamic grouping, filtering and sorting.
- Sales performance indicators and data visualization.
- Combined filters for detailed sales analysis.
- CSV export of sales summary results.

### Security

- JWT authentication.
- Role-based authorization.
- bcrypt password hashing.
- Parameterized SQL queries.
- Database-level business rule validation.
- Input validation and structured error handling.

## Technology Stack

| Component | Technology |
|---|---|
| Frontend | HTML, CSS, JavaScript |
| Backend | Node.js, Express |
| Database | PostgreSQL |
| Database Programming | SQL, PL/pgSQL |
| Authentication | JWT, bcrypt |
| API Testing | Postman |
| Version Control | Git, GitHub |

## Project Structure

    ecommerce/
    ├── config/
    ├── controllers/
    ├── docs/
    ├── middleware/
    ├── models/
    ├── public/
    ├── routes/
    ├── sql/
    ├── app.js
    ├── package.json
    └── README.md

## Installation and Setup

### 1. Install Dependencies

Navigate to the ecommerce directory and run:

    npm install

### 2. Configure PostgreSQL

Create a new PostgreSQL database and restore the provided
final database backup according to the CA1 setup guide.

The following file contains the exported database schema
and user-defined functions:

    functions_&_stored_procedures.sql

This file is provided for database structure and function
review. Do not execute it again on an already restored
database.

Configure the required database permissions using:

    sql/12_review_comment_permissions.sql
    sql/25_dashboard_permissions.sql

Adjust the database role names to match the local
PostgreSQL application user before executing these scripts.

### 3. Configure Environment Variables

Create a local .env file containing the required database
connection settings, application port and JWT configuration.

The environment variable names must match those used by
the database configuration and authentication controller.

Do not commit the .env file to version control.

### 4. Start the Application

Run the application from the ecommerce directory:

    node app.js

Open the application in a browser:

    http://localhost:3000/auth/login/

## Application Pages

| Page | URL |
|---|---|
| Login | /auth/login/ |
| Registration | /auth/register/ |
| Product Browsing | /product/retrieve/ |
| Create Review | /review/create/ |
| Retrieve Reviews | /review/retrieve/all/ |
| Update Review | /review/update/ |
| Delete Review | /review/delete/ |
| Sales Dashboard | /admin/dashboard/salesOrderSummary/ |

## Database Functions

The project implements the following PostgreSQL functions:

- create_review
- get_reviews
- update_review
- delete_review
- create_comment
- get_comments
- delete_comment
- get_sale_order_summary
- get_sale_order_kpi

Business rule validation and sales data processing are
performed at the database level.

## Testing

The project includes SQL test scripts and Postman API testing.

Testing covers:

- Review CRUD operations
- Hierarchical comment operations
- Database constraints and validation
- Ownership and access control
- Sales filtering, grouping and aggregation
- Authentication and authorization
- Application error handling

## Documentation

Additional project documentation is available in:

- docs/database-design.md
- docs/final-review.md

These documents describe the database design, implementation
decisions, testing coverage and known limitations.

