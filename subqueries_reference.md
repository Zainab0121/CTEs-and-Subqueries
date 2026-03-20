# Subqueries — Reference Notes

## What Is a Subquery?

A subquery is a SELECT statement nested inside another SQL statement. The inner query runs first and produces a result set. The outer query then uses that result set exactly like a table, a list of values, or a single value.

You can nest subqueries inside SELECT, FROM, WHERE, and HAVING clauses — each placement has a different name and use case.

### Three placements, three names

| Placement | Name | Use case |
|-----------|------|---------|
| In `FROM` | Derived table (inline view) | Produces a temporary table |
| In `WHERE` / `HAVING` | Filter subquery | IN, scalar value, or existence check |
| In `SELECT` | Scalar subquery | Returns one value as an extra column |

---

## Section 5 — Subqueries in WHERE (Scalar & IN)

### Scalar Subquery

Returns exactly **one value** (one row, one column). Used like a constant.

```sql
-- Find employees who earn above the company-wide average salary
SELECT name, department, salary
FROM employees
WHERE salary > (
    SELECT AVG(salary)
    FROM employees
)
ORDER BY salary DESC;

-- The inner query runs once, returns e.g. 76900.00
-- The outer query then filters: WHERE salary > 76900.00
```

> **Rule:** A scalar subquery MUST return exactly one row and one column.
> - More than one row → PostgreSQL error
> - Zero rows → result is NULL (no rows pass the filter)

---

### IN Subquery

Use `IN` when the subquery returns a **list of values** and you want to match any of them.

```sql
-- Employees who have made at least one sale
SELECT name, department, salary
FROM employees
WHERE emp_id IN (
    SELECT DISTINCT emp_id
    FROM sales
)
ORDER BY name;

-- Inverse: employees who have made NO sales
SELECT name, department
FROM employees
WHERE emp_id NOT IN (
    SELECT DISTINCT emp_id
    FROM sales
);
```

> **⚠️ NOT IN and NULLs — a common trap**
> If even one value in the subquery result is NULL, `NOT IN` returns **no rows at all** — because NULL comparisons are always unknown.
> Safe alternative: use `NOT EXISTS` instead of `NOT IN` whenever NULLs are possible.

---

## Section 6 — Correlated Subqueries

A correlated subquery references a column from the outer query. Unlike a plain subquery (which runs once), a correlated subquery **re-runs for every row** of the outer query.

### Correlated vs Non-correlated

| | Non-correlated | Correlated |
|--|---------------|-----------|
| References outer query? | No | Yes |
| Runs how many times? | Once | Once per outer row |
| Performance | Faster | Can be slow on large tables |

```sql
-- For each employee, show their salary and the highest salary in their department
SELECT
    e1.name,
    e1.department,
    e1.salary,
    (SELECT MAX(e2.salary)
     FROM employees e2
     WHERE e2.department = e1.department) AS dept_max
FROM employees e1
ORDER BY e1.department, e1.salary DESC;

-- Note: equivalent to MAX() OVER (PARTITION BY department)
-- The window function version is faster on large tables
```

### Correlated subquery vs window function

| Use a window function when... | Use a correlated subquery when... |
|------------------------------|----------------------------------|
| You want the result as an extra column alongside all rows | You need to filter rows based on a per-row aggregation (WHERE clause) |
| Cleaner and faster | Logic is clearer as a subquery |

---

## Section 7 — EXISTS and NOT EXISTS

`EXISTS` tests whether a subquery returns **any rows at all**. Faster than `IN` for large datasets and handles NULLs correctly.

```sql
-- Employees who have made at least one sale over 5000
SELECT e.name, e.department
FROM employees e
WHERE EXISTS (
    SELECT 1           -- SELECT 1 is a convention: we only care if a row exists
    FROM sales s
    WHERE s.emp_id = e.emp_id
    AND s.amount > 5000
);

-- NOT EXISTS: employees with NO sale over 5000
SELECT e.name, e.department
FROM employees e
WHERE NOT EXISTS (
    SELECT 1
    FROM sales s
    WHERE s.emp_id = e.emp_id
    AND s.amount > 5000
);
```

> **Why SELECT 1 inside EXISTS?**
> EXISTS only checks whether the subquery returns at least one row — it ignores the actual values. Writing `SELECT 1` makes it clear the columns don't matter. `SELECT *` and `SELECT NULL` work identically — it is a style convention.

### IN vs EXISTS comparison

| | IN / NOT IN | EXISTS / NOT EXISTS |
|--|------------|-------------------|
| NULLs in subquery result | NOT IN breaks (returns 0 rows) | NOT EXISTS handles correctly |
| Performance (large tables) | Can be slow — builds full list first | Stops at first match (short-circuits) |
| Readability | Clear for simple value lists | Clearer when filtering by row existence |
| When to use | Short lists of known values | Checking existence, especially with NULLs |

---

## Section 8 — Derived Tables (Subquery in FROM)

A derived table is a subquery in the `FROM` clause. Acts like a temporary table for the duration of the query.

```sql
-- Find departments where the average salary exceeds 75000
SELECT dept_summary.department, dept_summary.avg_salary
FROM (
    SELECT department, AVG(salary) AS avg_salary
    FROM employees
    GROUP BY department
) AS dept_summary               -- alias is REQUIRED in PostgreSQL
WHERE dept_summary.avg_salary > 75000
ORDER BY dept_summary.avg_salary DESC;

-- Equivalent CTE version (usually more readable)
WITH dept_summary AS (
    SELECT department, AVG(salary) AS avg_salary
    FROM employees
    GROUP BY department
)
SELECT * FROM dept_summary WHERE avg_salary > 75000;
```

### Derived Table vs CTE

| | Derived Table | CTE |
|--|--------------|-----|
| Definition | Inline in FROM | Top of query with WITH |
| Reusable in same query? | No | Yes |
| Readability | Gets messy when nested | Much cleaner |
| Performance | Identical | Identical |
| Best for | Simple one-off filters | Complex logic, reused results |

> **Key rule:** A derived table alias is **REQUIRED** in PostgreSQL. Omitting it causes a syntax error.

---

## Section 9 — Subqueries vs CTEs vs Window Functions

| | Subquery | CTE | Window Function |
|--|----------|-----|----------------|
| Defined where? | Inline (FROM, WHERE, SELECT) | Top of query with WITH | Inside SELECT with OVER() |
| Can be reused? | No — rewrite each time | Yes — reference by name | Per-column only |
| Collapses rows? | Depends on query inside | Depends on query inside | Never — rows are kept |
| Use for filtering? | Yes (WHERE, HAVING) | Only via outer query | No — must wrap in CTE/subquery |
| Recursive? | No | Yes (WITH RECURSIVE) | No |
| Readability | Can get deeply nested | Best for complex logic | Best for column annotations |
| Best for... | Simple one-off filters and existence checks | Multi-step logic, reusable results | Rankings, running totals, comparisons across rows |

---

## Quick Reference

| Pattern | Syntax | Use case |
|---------|--------|---------|
| Scalar subquery | `WHERE col > (SELECT AVG(col) FROM t)` | Filter by a single computed value |
| IN subquery | `WHERE id IN (SELECT id FROM t WHERE ...)` | Match any value from a list |
| NOT IN subquery | `WHERE id NOT IN (SELECT id FROM t)` | Exclude values — avoid if NULLs possible |
| EXISTS | `WHERE EXISTS (SELECT 1 FROM t WHERE ...)` | Check row existence; handles NULLs correctly |
| NOT EXISTS | `WHERE NOT EXISTS (SELECT 1 FROM t WHERE ...)` | Absence check; safer than NOT IN |
| Correlated (WHERE) | `WHERE col > (SELECT ... WHERE t2.id = t1.id)` | Per-row computation for filtering |
| Correlated (SELECT) | `SELECT (SELECT MAX(x) FROM t2 WHERE ...) AS y` | Per-row scalar value as a column |
| Derived table | `FROM (SELECT ... FROM t) AS alias` | Treat query result as a table |

---

## Reflection Questions

1. What is the difference between a correlated and a non-correlated subquery? Which one runs once and which runs per row?
2. When would you use EXISTS instead of IN? Give a specific example where IN would give the wrong answer.
3. A derived table and a CTE often produce identical results. What are two reasons you would choose a CTE over a derived table?
4. Can a scalar subquery appear in the SELECT clause? What constraint must it satisfy, and what happens if it is violated?
5. You need to find the highest-paid employee per department. List three different SQL approaches. For each, write one sentence on its trade-off.
6. When would a correlated subquery be preferable to a window function for the same problem?
