
# Database Design

## 1. Overview

The HydroMax Shop database extends the existing e-commerce database
with review management, hierarchical comments and sales analytics.

The original five database tables are retained without structural
modification:

- member
- member_role
- product
- sale_order
- sale_order_item

Two additional entities, review and comment, support the review
and discussion features.

## 2. Design Assumptions

### 2.1 Review Management

- Each member can create only one review per product, regardless
  of the number of completed purchases.
- Members can only review products purchased through completed orders.
- Review ratings must be integers between 1 and 5.
- Review content must not be empty or contain only whitespace.
- Members can only update or delete their own reviews.
- Deleting a review permanently removes all associated comments.

### 2.2 Comment Management

- Each comment belongs to exactly one review.
- Comments support multiple levels of nested replies.
- A parent comment and its replies must belong to the same review.
- Comment content must not be empty or contain only whitespace.
- Review authors cannot create direct comments on their own reviews.
- Review authors can reply to comments created by other members.
- Members can only delete their own comments.
- Existing comments cannot be edited.

### 2.3 Comment Deletion

Individual comments use hard deletion instead of soft deletion.

Before a comment is deleted, its immediate child comments are
reassigned to the deleted comment's parent.

If the deleted comment is a root-level comment, its immediate
children become root-level comments.

This approach preserves other members' contributions while
permanently removing the selected comment.

Deleting an entire review removes all associated comments through
cascade deletion.

## 3. Design Justifications

### 3.1 Normalization

Reviews and comments are stored as separate entities to minimize
data redundancy and maintain clear relationships between members,
products, reviews and comments.

### 3.2 Adjacency List Model

A self-referencing parent_comment_id supports flexible hierarchical
comment structures without requiring a fixed maximum nesting depth.

Recursive Common Table Expressions (CTEs) are used to retrieve
comments in hierarchical order.

### 3.3 Composite Foreign Key

The composite foreign key ensures that a reply cannot reference
a parent comment belonging to another review.

Additional validation within the comment creation function
provides meaningful error messages when this rule is violated.

### 3.4 Data Integrity

Primary keys, foreign keys, unique constraints and check constraints
maintain structural consistency and enforce applicable database rules.

Stored functions provide additional validation for business rules
that cannot be enforced through simple constraints alone.

### 3.5 Indexing

Indexes support efficient review retrieval, comment retrieval
and hierarchical traversal.

### 3.6 Referential Integrity

Cascade deletion prevents orphan comments when a review is removed.

Child comment reparenting preserves existing replies when an
individual parent comment is deleted.

### 3.7 Transaction Safety

Database operations use PostgreSQL transaction semantics to maintain
consistency when multiple related changes are required.

Row-level locking is used where appropriate to reduce concurrency
issues during ownership validation, updates and deletion.

## 4. Database Functions

### 4.1 Review Functions

| Function | Description |
|---|---|
| create_review | Creates a review after validating purchase eligibility, rating, content and duplicate reviews. |
| get_reviews | Retrieves a member's reviews with related product information and comment counts. |
| update_review | Updates an existing review after validating ownership and input. |
| delete_review | Deletes an owned review and all associated comments. |

### 4.2 Comment Functions

| Function | Description |
|---|---|
| create_comment | Creates a direct comment or nested reply after validating access rules and parent relationships. |
| get_comments | Retrieves comments recursively in hierarchical order. |
| delete_comment | Deletes an owned comment while preserving its child comments through reparenting. |

### 4.3 Sales Analytics Functions

| Function | Description |
|---|---|
| get_sale_order_summary | Retrieves grouped sales statistics with dynamic filtering, sorting and aggregation. |
| get_sale_order_kpi | Retrieves overall sales performance indicators for the selected filters. |

## 5. Sales Analytics Design

The sales analytics functions retrieve information from the
existing member, product, sale_order and sale_order_item tables.

### 5.1 Grouping Dimensions

The dashboard supports the following grouping dimensions:

- Overall summary
- Product type
- Individual product
- Gender
- Age group
- Order month
- Member

### 5.2 Filtering

Sales records can be filtered using:

- Start date
- End date
- Gender
- Age group
- Product type
- Order status

Multiple filters can be applied simultaneously.

### 5.3 Aggregation

The dashboard provides the following metrics:

- Total orders
- Unique customers
- Unique products
- Total quantity
- Total revenue
- Average order value
- Latest order date

Overall KPI values are calculated independently rather than
by summing grouped results. This prevents double counting
when the same order or customer appears in multiple groups.

### 5.4 Sorting

Sales summary results support dynamic sorting by grouping name
and aggregated metrics in ascending or descending order.

Supported grouping dimensions, filters and sorting parameters
are validated within the database functions.

### 5.5 Sales Calculation Assumptions

Completed orders are selected by default.

Sales values are calculated using order item quantities and
the current product unit prices.

Since historical unit prices are not stored in the existing
sale_order_item table, the calculated revenue may differ from
the actual historical transaction amounts.

When non-completed orders are included, their calculated values
represent estimated order values rather than realized revenue.

For filtered or grouped results, average order value represents
the matching sales value divided by the number of distinct
matching orders.

## 6. Security and Access Control

### 6.1 Database-Level Validation

Stored functions enforce business rules, including:

- Purchase eligibility
- Review ownership
- Comment ownership
- Rating validation
- Content validation
- Duplicate review prevention
- Parent comment validation
- Review author commenting restrictions
- Sales filter and sorting validation

Validation errors are propagated to the application so that
meaningful feedback can be displayed to users.

### 6.2 Application-Level Authentication

JSON Web Tokens (JWTs) are used to authenticate API requests.

The authenticated member ID is obtained from the verified token
rather than trusting a member ID supplied by the client.

### 6.3 Role-Based Authorization

Administrative sales dashboard endpoints require administrator
authorization.

The authorization middleware verifies the authenticated role
and checks the member's current role in the database.

### 6.4 SQL Injection Prevention

Parameterized SQL queries are used when calling database
functions and retrieving application data.

User-provided filter values are passed as query parameters
rather than concatenated into SQL statements.

### 6.5 Database Permissions

Database permissions are configured to allow the application
to perform the required review, comment and sales operations.

Dashboard function execution privileges are explicitly granted
to the application database role.

## 7. Application Integration

The application follows the Model-View-Controller (MVC) pattern.

- Models communicate with PostgreSQL and execute database functions.
- Controllers process requests and handle application responses.
- Routes define API endpoints and apply authentication middleware.
- Views provide interactive interfaces for members and administrators.

Business rules for review and comment management are enforced
within the database functions.

Sales filtering, grouping, sorting and aggregation are performed
at the database level.

## 8. Implementation Limitations

- Historical sales prices are unavailable in the original database
  schema.
- Individual comment deletion may change the nesting level of
  surviving replies.
- Deleted comments are permanently removed and cannot be restored
  through the application.
- A reply created by a review author may become a root-level
  comment after its parent is deleted.
- JWTs are stored in browser localStorage, which remains vulnerable
  to token theft if a cross-site scripting vulnerability exists.

These limitations reflect the existing database structure and
the implementation decisions made for the project.
