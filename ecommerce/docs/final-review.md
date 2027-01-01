
# Final Project Review

## 1. Project Overview

**Project:** HydroMax Shop E-Commerce System

**Module:** ST0525 Database Systems

**Assessment:** CA1

The project extends the existing e-commerce application with
database-driven review management, hierarchical comments and
an administrative sales analytics dashboard.

The application integrates PostgreSQL database functions with
a Node.js and Express backend and interactive frontend pages.

## 2. Functional Implementation

### 2.1 Review Management

| Feature | Implementation Status |
|---|---|
| Create review | Implemented |
| Retrieve member reviews | Implemented |
| Update review | Implemented |
| Delete review | Implemented |
| Completed purchase validation | Implemented |
| Duplicate review prevention | Implemented |
| Rating validation | Implemented |
| Content validation | Implemented |
| Review ownership validation | Implemented |
| Cascade deletion of associated comments | Implemented |

### 2.2 Comment Management

| Feature | Implementation Status |
|---|---|
| Create direct comment | Implemented |
| Create nested reply | Implemented |
| Retrieve hierarchical comments | Implemented |
| Delete owned comment | Implemented |
| Parent comment validation | Implemented |
| Cross-review reply prevention | Implemented |
| Review author commenting restrictions | Implemented |
| Comment ownership validation | Implemented |
| Child comment reparenting | Implemented |

### 2.3 Sales Analytics Dashboard

| Feature | Implementation Status |
|---|---|
| Multi-table joins | Implemented |
| Sales aggregation | Implemented |
| Dynamic grouping | Implemented |
| Date range filtering | Implemented |
| Gender filtering | Implemented |
| Age group filtering | Implemented |
| Product type filtering | Implemented |
| Order status filtering | Implemented |
| Combined filters | Implemented |
| Dynamic sorting | Implemented |
| Independent KPI calculations | Implemented |
| Interactive data visualization | Implemented |
| CSV export | Implemented |
| Administrator authorization | Implemented |

## 3. Database Function Inventory

| Function | Purpose |
|---|---|
| create_review | Create a validated product review |
| get_reviews | Retrieve reviews belonging to a member |
| update_review | Update an owned review |
| delete_review | Delete an owned review and associated comments |
| create_comment | Create a direct comment or nested reply |
| get_comments | Retrieve comments in hierarchical order |
| delete_comment | Delete an owned comment and preserve child replies |
| get_sale_order_summary | Retrieve filtered and grouped sales statistics |
| get_sale_order_kpi | Retrieve overall sales performance indicators |

All database functions are integrated with the application
through the corresponding model and controller layers.

## 4. Database Testing

### 4.1 Review Function Testing

The review test scripts cover:

- Successful review creation
- Completed purchase eligibility
- Invalid member and product identifiers
- Invalid ratings
- Empty and whitespace-only content
- Duplicate review prevention
- Review retrieval
- Review ownership validation
- Successful review updates
- Successful review deletion
- Cascade deletion of associated comments
- Review lifecycle integration

### 4.2 Comment Function Testing

The comment test scripts cover:

- Successful direct comment creation
- Successful nested reply creation
- Review author commenting restrictions
- Invalid parent comments
- Cross-review reply prevention
- Empty comment content
- Recursive comment retrieval
- Hierarchical ordering
- Comment ownership validation
- Child comment reparenting
- Comment lifecycle integration
- Review cascade deletion

### 4.3 Sales Analytics Testing

The sales analytics test scripts cover:

- Multiple grouping dimensions
- Aggregated sales metrics
- Distinct order and customer counts
- Date range filtering
- Gender filtering
- Age group filtering
- Product type filtering
- Order status filtering
- Combined filtering
- Ascending and descending sorting
- Invalid grouping dimensions
- Invalid filter parameters
- Invalid sorting parameters
- Empty result sets
- Independent KPI calculations

### 4.4 SQL Test Script Inventory

| SQL Script | Testing Scope |
|---|---|
| 02_schema_tests.sql | Database schema and constraints |
| 04_create_review_tests.sql | Review creation |
| 06_get_reviews_tests.sql | Review retrieval |
| 08_update_review_tests.sql | Review updates |
| 10_delete_review_tests.sql | Review deletion |
| 11_review_integration_tests.sql | Review lifecycle |
| 14_create_comment_tests.sql | Comment creation |
| 16_get_comments_tests.sql | Recursive comment retrieval |
| 18_delete_comment_tests.sql | Comment deletion |
| 19_comment_integration_tests.sql | Comment lifecycle |
| 21_sale_order_summary_tests.sql | Sales summary |
| 24_advanced_summary_tests.sql | Advanced filters, sorting and KPIs |

The database test scripts provide repeatable validation of
individual functions and integrated database operations.

Final regression results should be verified against the latest
database function definitions before submission.

## 5. API Testing

Postman was used during development to verify API functionality,
authentication, authorization and error handling.

### 5.1 Review API

| Method | Endpoint |
|---|---|
| POST | /api/reviews |
| GET | /api/reviews |
| PUT | /api/reviews/:id |
| DELETE | /api/reviews/:id |

The review API tests were reported as passed during development.

### 5.2 Comment API

| Method | Endpoint |
|---|---|
| POST | /api/comments |
| GET | /api/comments/review/:reviewId |
| DELETE | /api/comments/:id |

The comment API tests were reported as passed during development,
including nested replies, ownership validation and deletion.

### 5.3 Product API

| Method | Endpoint |
|---|---|
| GET | /api/product/retrieve/all |
| GET | /api/product/retrieve/:id |

The product retrieval endpoints support product browsing and
retrieval of product-specific review information.

### 5.4 Administrative API

| Method | Endpoint |
|---|---|
| GET | /api/admin/sales-summary |
| GET | /api/admin/sales-kpi |
| GET | /api/admin/sales-dashboard |

A set of 23 Postman tests was completed successfully during
development.

The tests covered:

- Valid sales queries
- Multiple grouping dimensions
- Combined filtering and sorting
- Invalid query parameters
- Missing authentication tokens
- Invalid authentication tokens
- Unauthorized member access
- Authorized administrator access
- Empty result sets

### 5.5 Authentication and Security Regression

A further set of 10 Postman tests was completed successfully
during the security improvement stage.

These tests covered:

- Missing authentication tokens
- Invalid authentication tokens
- Authenticated member access
- Unauthorized dashboard access
- Authorized administrator access
- Dashboard date serialization
- Invalid login input types
- SQL injection input during login
- Malformed JSON request bodies
- Unauthorized review modification

## 6. Frontend Implementation

### 6.1 Authentication Pages

- Member registration
- Member login
- Required field validation
- Email validation
- Date of birth validation
- Password length validation
- Duplicate submission prevention
- Backend error message display
- Role-based page redirection

### 6.2 Review Pages

- Review creation
- Member review retrieval
- Review modification
- Review deletion
- Rating and content display
- Backend validation feedback

### 6.3 Product and Comment Interface

- Product browsing
- Product review display
- Expandable review sections
- Hierarchical comment display
- Direct comment creation
- Nested reply creation
- Owned comment deletion
- Review author identification
- Ownership-based action visibility

### 6.4 Administrative Dashboard

- Sales KPI cards
- Dynamic grouping controls
- Combined filtering controls
- Dynamic sorting controls
- Sales data visualization
- Sales summary table
- CSV export
- Loading and empty-result states
- Responsive page layout

## 7. Security Review

### 7.1 Authentication

- JWT-based authentication
- Token signature verification
- Token expiration validation
- Authorization header validation
- Authentication payload validation
- bcrypt password hashing

### 7.2 Authorization

- Protected review and comment endpoints
- Review ownership validation
- Comment ownership validation
- Administrator-only dashboard endpoints
- Database-backed administrator role verification

### 7.3 SQL Injection Prevention

- Parameterized SQL queries
- Parameterized database function calls
- Validated dashboard grouping parameters
- Validated dashboard filtering parameters
- Validated dashboard sorting parameters

### 7.4 Cross-Site Scripting Mitigation

- Safe text rendering for review and comment content
- Safe text rendering for application feedback messages
- Avoidance of direct HTML insertion for user-generated content
  in the implemented review and comment rendering logic

### 7.5 Sensitive Information Protection

- Environment-based database configuration
- Environment-based JWT secret configuration
- Exclusion of .env files from Git tracking
- Removal of unnecessary personal information logging
- Removal of publicly displayed demo credentials
- Sanitized server-side error logging

Previously committed credentials must be rotated if they remain
valid. Removing credentials from the current working tree does
not remove them from existing Git history.

### 7.6 Additional Security Measures

- Request body size limits
- Malformed JSON handling
- Generic internal server error responses
- Database permission configuration
- CSV formula injection mitigation
- Removal of unnecessary Express identification headers

## 8. Error Handling

The application uses appropriate HTTP status codes to
communicate request outcomes.

| Status Code | Description |
|---|---|
| 200 | Successful retrieval, update or deletion |
| 201 | Successful resource creation |
| 400 | Invalid request or input |
| 401 | Missing or invalid authentication |
| 403 | Insufficient permissions |
| 404 | Resource not found |
| 409 | Duplicate resource or conflicting operation |
| 413 | Request body exceeds the configured limit |
| 500 | Internal server error |

Database validation messages are translated into meaningful
application responses where appropriate.

Unexpected internal errors are handled without intentionally
exposing sensitive database information to the client.

## 9. Known Limitations

- Historical product prices are unavailable in the original schema.
- Sales revenue is calculated using current product unit prices.
- Non-completed orders represent estimated rather than realized
  sales values.
- Individual comment deletion may change the hierarchy of
  surviving replies.
- Permanently deleted reviews and comments cannot be restored
  through the application.
- JWTs are stored in browser localStorage and remain vulnerable
  to theft if an XSS vulnerability exists.
- Dependency vulnerability scanning requires separate verification.
- The final combined SQL installation requires validation
  against the target PostgreSQL database.

## 10. Final Regression Checklist

### 10.1 Database

- [ ] Confirm all required database functions exist.
- [ ] Confirm review and comment constraints match the design.
- [ ] Run the final review integration tests.
- [ ] Run the final comment integration tests.
- [ ] Run the advanced sales summary tests.
- [ ] Verify application database permissions.
- [ ] Verify the combined database function installation script.

### 10.2 Authentication

- [ ] Register a new member.
- [ ] Log in as a regular member.
- [ ] Log in as an administrator.
- [ ] Reject invalid login credentials.
- [ ] Reject invalid registration input.
- [ ] Confirm demo credentials are no longer displayed.
- [ ] Confirm sensitive information is not logged.

### 10.3 Review and Comment Features

- [ ] Create a review for an eligible product.
- [ ] Retrieve the member's reviews.
- [ ] Update an owned review.
- [ ] Reject unauthorized review modification.
- [ ] Create a direct comment.
- [ ] Create a nested reply.
- [ ] Delete an owned comment.
- [ ] Verify child comment reparenting.
- [ ] Delete a review and verify comment cascade deletion.

### 10.4 Sales Dashboard

- [ ] Verify administrator-only access.
- [ ] Verify KPI values.
- [ ] Verify grouping dimensions.
- [ ] Verify combined filters.
- [ ] Verify ascending and descending sorting.
- [ ] Verify data visualization.
- [ ] Verify CSV export.
- [ ] Verify empty-result handling.

### 10.5 Repository and Submission

- [ ] Confirm .env is excluded from Git tracking.
- [ ] Confirm node_modules is excluded from Git tracking.
- [ ] Review previously exposed credentials.
- [ ] Review dependency vulnerability scan results.
- [ ] Confirm unused files have been removed.
- [ ] Confirm README documentation is complete.
- [ ] Confirm database design documentation is accurate.
- [ ] Confirm the required functions and stored procedures SQL file exists.
- [ ] Review staged changes before the final commit.
- [ ] Push the final commit to GitHub.

## 11. Conclusion

The project implements database-driven review management,
hierarchical comments and administrative sales analytics.

The implementation demonstrates the use of relational database
design, stored functions, recursive queries, multi-table joins,
aggregation, filtering, sorting and application integration.

Authentication, authorization, input validation and error
handling have been incorporated to improve application security
and reliability.

The final submission should be completed after the remaining
regression and repository checks have been verified.
