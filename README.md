# CTEs and Subqueries

A complete reference on CTEs and subqueries — with worked exercises and summaries worth coming back to.

---

## Repo Structure

```
├── Employees.sql                ← employees table setup and sample data
├── Sales.sql                    ← sales table setup and sample data
│
├── subqueries_reference.md
│
├── CTEs.sql
└── ctes_summary.md
```

---

## Subqueries

| Placement | Name | Use case |
|-----------|------|---------|
| In `FROM` | Derived table | Produces a temporary table |
| In `WHERE` / `HAVING` | Filter subquery | Scalar value, IN, or existence check |
| In `SELECT` | Scalar subquery | Returns one value as an extra column |

**Scalar** — returns exactly one value, used like a constant in `WHERE`:
```sql
WHERE salary > (SELECT AVG(salary) FROM employees)
```

**IN** — matches against a list of values returned by the subquery:
```sql
WHERE emp_id IN (SELECT DISTINCT emp_id FROM sales)
```

**EXISTS** — checks whether the subquery returns any rows at all:
```sql
WHERE EXISTS (SELECT 1 FROM sales s WHERE s.emp_id = e.emp_id AND s.amount > 5000)
```

> `NOT IN` breaks silently when the subquery contains NULLs — use `NOT EXISTS` instead.

**Correlated** — re-runs for every row in the outer query, referencing its columns:
```sql
(SELECT MAX(e2.salary) FROM employees e2 WHERE e2.department = e1.department)
```

---

## CTEs

| | CTE | Subquery |
|--|-----|---------|
| Reusable in same query? | Yes | No |
| Chainable? | Yes | Gets deeply nested |
| Performance | Identical | Identical |
| Best for | Multi-step logic | Simple one-off filters |

**Basic syntax:**
```sql
WITH cte_name AS (
    SELECT ...
)
SELECT * FROM cte_name;
```

**Stacking CTEs** — one `WITH`, separated by commas:
```sql
WITH cte_one AS (
    SELECT ...
),
cte_two AS (
    SELECT ... FROM cte_one   -- can reference any CTE defined above it
)
SELECT * FROM cte_two;
```

> Use `* 100.0` not `* 100` for percentage calculations — integer division truncates the result.

---

## When to Use What

| I need to... | Use |
|-------------|-----|
| Filter by a single computed value | Scalar subquery |
| Match against a list | `IN` subquery |
| Check row existence | `EXISTS` |
| Avoid NULL traps in exclusion | `NOT EXISTS` over `NOT IN` |
| Filter on a window function result | CTE |
| Reuse a result multiple times in one query | CTE |
| Multi-step logic with joins and aggregations | Stacked CTEs |
