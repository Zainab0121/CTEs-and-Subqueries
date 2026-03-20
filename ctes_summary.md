# Common Table Expressions (CTEs) — Summary

## What Is a CTE?

A CTE (Common Table Expression) is a named temporary result set defined at the top of a query and referenced like a regular table. It only exists for the duration of that one query.

> **Think of it as:** giving a name to a query so you can refer to it cleanly instead of nesting everything inside each other.

---

## Basic Syntax

```sql
WITH cte_name AS (
    SELECT ...      -- the CTE query
)
SELECT *
FROM cte_name;      -- reference it like a table
```

---

## Simple Example

**Without a CTE** — nested and hard to read:

```sql
SELECT *
FROM (
    SELECT name, department, salary,
           AVG(salary) OVER (PARTITION BY department) AS dept_avg
    FROM employees
) AS sub
WHERE salary > dept_avg;
```

**With a CTE** — clean and readable:

```sql
WITH dept_averages AS (
    SELECT name, department, salary,
           AVG(salary) OVER (PARTITION BY department) AS dept_avg
    FROM employees
)
SELECT *
FROM dept_averages
WHERE salary > dept_avg;
```

Same result, much easier to follow.

---

## Stacking CTEs

You can chain multiple CTEs together under a single `WITH`, separated by commas:

```sql
WITH cte_one AS (
    SELECT ...
    FROM employees
),
cte_two AS (
    SELECT ...
    FROM cte_one            -- can reference the previous CTE
),
cte_three AS (
    SELECT ...
    FROM cte_two            -- can reference any CTE defined above it
)
SELECT *
FROM cte_three;             -- main query at the end
```

### Rules for stacking

- Only **one** `WITH` keyword — no matter how many CTEs you have
- Each CTE separated by a **comma** — except the last one before the main query
- Each CTE can reference any CTE **defined above it** — not ones below it
- The main `SELECT` can reference **any** of the CTEs

---

## Practical Stacking Example

Build up in layers — each CTE adds one step of logic:

```sql
WITH dept_stats AS (
    -- Step 1: calculate department averages (plain GROUP BY)
    SELECT
        department,
        AVG(salary) AS dept_avg,
        MAX(salary) AS dept_max
    FROM employees
    GROUP BY department
),
ranked_employees AS (
    -- Step 2: rank employees and join to dept stats
    SELECT
        e.name,
        e.department,
        e.salary,
        d.dept_avg,
        RANK() OVER (PARTITION BY e.department ORDER BY e.salary DESC) AS dept_rank
    FROM employees e
    JOIN dept_stats d ON e.department = d.department
)
-- Step 3: filter and format in the outer query
SELECT
    name,
    department,
    salary,
    dept_avg,
    dept_rank,
    CASE
        WHEN dept_rank = 1 THEN 'Top Earner'
        ELSE 'Runner Up'
    END AS label
FROM ranked_employees
WHERE dept_rank IN (1, 2);
```

The outer query is clean — all the heavy lifting is done inside the CTEs.

---

## Filtering on Window Function Results

You cannot use a window function in a `WHERE` clause directly. A CTE is the cleanest fix:

```sql
-- ❌ This will ERROR
SELECT name, RANK() OVER (ORDER BY salary DESC) AS rnk
FROM employees
WHERE rnk = 1;

-- ✅ Correct — wrap in a CTE first
WITH ranked AS (
    SELECT
        name,
        department,
        salary,
        RANK() OVER (PARTITION BY department ORDER BY salary DESC) AS dept_rank
    FROM employees
)
SELECT *
FROM ranked
WHERE dept_rank = 1;
```

---

## Percentage Calculations in the Outer Query

A common pattern — define totals in a CTE, then calculate percentages in the outer query:

```sql
WITH dept_totals AS (
    SELECT
        e.department,
        SUM(s.amount) AS total_sales
    FROM sales s
    JOIN employees e ON s.emp_id = e.emp_id
    GROUP BY e.department
)
SELECT
    e.name,
    e.department,
    s.amount,
    dt.total_sales,
    ROUND((s.amount * 100.0 / dt.total_sales), 1) AS pct_of_dept_total
FROM sales s
JOIN employees e ON s.emp_id = e.emp_id
JOIN dept_totals dt ON e.department = dt.department;
```

> **Note:** Use `* 100.0` not `* 100` — this forces decimal division. Integer division truncates the result and gives wrong answers.

---

## Reusing a LAG Result With a CTE

You cannot reference a column alias in the same `SELECT` it was defined. CTEs solve this cleanly:

```sql
-- ❌ Does not work — prev_sale doesn't exist yet
SELECT
    amount,
    LAG(amount, 1, 0) OVER (PARTITION BY emp_id ORDER BY sale_date) AS prev_sale,
    amount - prev_sale AS change_vs_prev
FROM sales;

-- ✅ Define LAG once in CTE, reuse alias freely in outer query
WITH lag_calculated AS (
    SELECT
        name,
        sale_date,
        amount,
        LAG(amount, 1, 0) OVER (PARTITION BY emp_id ORDER BY sale_date) AS prev_sale
    FROM sales
)
SELECT
    name,
    sale_date,
    amount,
    prev_sale,
    amount - prev_sale AS change_vs_prev
FROM lag_calculated;
```

---

## Full Multi-CTE Example

Combining window functions, GROUP BY, JOINs, and percentage calculations:

```sql
WITH sales_metrics AS (
    -- running total and rank per region
    SELECT
        e.name,
        s.sale_id,
        e.department,
        s.region,
        s.sale_date,
        s.amount,
        SUM(s.amount) OVER (PARTITION BY s.region ORDER BY s.sale_date) AS reg_running_total,
        RANK() OVER (PARTITION BY s.region ORDER BY s.amount DESC) AS reg_rank
    FROM sales s
    JOIN employees e ON s.emp_id = e.emp_id
),
dept_totals AS (
    -- total sales per department
    SELECT
        e.department,
        SUM(s.amount) AS total_sales
    FROM sales s
    JOIN employees e ON s.emp_id = e.emp_id
    GROUP BY e.department
)
SELECT
    sm.name,
    sm.department,
    sm.region,
    sm.amount,
    sm.reg_running_total,
    sm.reg_rank,
    dt.total_sales,
    ROUND((sm.amount * 100.0 / dt.total_sales), 1) AS pct_of_dept_total
FROM sales_metrics sm
JOIN dept_totals dt ON sm.department = dt.department
ORDER BY sm.department, sm.region, sm.sale_date;
```

---

## CTEs vs Subqueries — When to Use Each

| | CTE | Subquery |
|--|-----|---------|
| Readability | Better for complex logic | Fine for simple one-off filters |
| Reusable in same query? | Yes — reference by name multiple times | No — rewrite each time |
| Can be chained? | Yes | Gets deeply nested fast |
| Performance | Identical in most cases | Identical in most cases |
| Best for | Multi-step logic, window function results | Simple filters used only once |

---

## Common Mistakes

| Mistake | Fix |
|---------|-----|
| Writing `WITH` before each CTE | Only one `WITH` — separate CTEs with commas |
| Referencing a CTE defined below the current one | CTEs can only reference CTEs defined above them |
| Forgetting the comma between CTEs | Every CTE except the last needs a comma after its closing `)` |
| Using `* 100` for percentages | Use `* 100.0` to force decimal division |
| Trying to filter on a window function in `WHERE` | Wrap in a CTE first, then filter in the outer query |
