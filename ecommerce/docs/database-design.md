# Database Design

## Design Assumptions

- Each member can create only one review per product, regardless of the number of completed purchases.
- Review ratings are restricted to integers between 1 and 5.
- Reviews and comments must contain non-empty content.
- Comments support multiple levels of nested replies.
- A parent comment and its replies must belong to the same review.
- Individual comments use soft deletion to preserve discussion history and prevent the removal of other members' replies.
- Deleting a review permanently removes all associated comments.

## Design Justifications

- **Normalization:** Reviews and comments are stored as separate entities to minimize data redundancy.
- **Adjacency List Model:** A self-referencing foreign key supports flexible hierarchical comment structures.
- **Composite Foreign Key:** Ensures that replies cannot reference comments belonging to another review.
- **Data Integrity:** Primary keys, foreign keys, unique constraints and check constraints enforce structural consistency.
- **Indexing:** Indexes support efficient review retrieval, comment retrieval and hierarchical traversal.
- **Referential Integrity:** Cascade deletion prevents orphan comments when a review is removed.

## Implementation Scope

Purchase eligibility, ownership validation, comment access control and soft deletion behavior will be implemented through stored functions in subsequent development stages.