-- Write a CTE called dept_stats that calculates per department: average salary, max salary, min salary, and headcount. 
-- This is a plain GROUP BY query inside the CTE.
WITH dept_stats AS(
	SELECT
		department,
		ROUND(AVG(salary),2) AS avg_salary,
		ROUND(MAX(salary),2) AS max_salary,
		ROUND(MIN(salary),2) AS min_salary,
		COUNT(*) AS emp_count
	FROM employees
	GROUP BY 1
)
SELECT * FROM dept_stats;

--Write a second CTE called ranked_employees that uses ROW_NUMBER() OVER (PARTITION BY department ORDER BY salary DESC) to rank employees within their department.
WITH ranked_employees AS(
	SELECT
		name,
		department,
		salary,
		ROW_NUMBER() OVER(PARTITION BY department ORDER BY salary DESC) AS emp_rank
	FROM employees	
)
 SELECT * FROM ranked_employees;

--In the main outer query, JOIN ranked_employees to dept_stats on department.
-- Show: employee name, department, salary, rank within department, dept average salary, and the difference between the employee's salary and the dept average.
WITH ranked_employees AS(
	SELECT
		name,
		department,
		salary,
		ROW_NUMBER() OVER(PARTITION BY department ORDER BY salary DESC) AS emp_rank
	FROM employees	
),

dept_stats AS(
	SELECT
		department,
		ROUND(AVG(salary),2) AS avg_salary,
		ROUND(MAX(salary),2) AS max_salary,
		ROUND(MIN(salary),2) AS min_salary,
		COUNT(*) AS emp_count
	FROM employees
	GROUP BY 1
)
SELECT 
	r.name,
	r.department,
	r.salary,
	r.emp_rank,
	d.avg_salary,
	r.salary - d.avg_salary AS diff_sal_avg
FROM ranked_employees r
JOIN dept_stats d
ON r.department = d.department;

-- Filter the outer query to show only rank 1 and rank 2 in each department (the top two earners per department).
WITH ranked_employees AS(
	SELECT
		name,
		department,
		salary,
		ROW_NUMBER() OVER(PARTITION BY department ORDER BY salary DESC) AS emp_rank
	FROM employees	
),

dept_stats AS(
	SELECT
		department,
		ROUND(AVG(salary),2) AS avg_salary,
		ROUND(MAX(salary),2) AS max_salary,
		ROUND(MIN(salary),2) AS min_salary,
		COUNT(*) AS emp_count
	FROM employees
	GROUP BY 1
)
SELECT *
FROM ranked_employees
WHERE emp_rank IN (1,2);

-- Add a final column: label each result row as 'Top Earner' if rank = 1, else 'Runner Up'. 
-- Use a CASE expression (not a window function) for this.
WITH ranked_employees AS(
	SELECT
		name,
		department,
		salary,
		ROW_NUMBER() OVER(PARTITION BY department ORDER BY salary DESC) AS emp_rank
	FROM employees	
),

dept_stats AS(
	SELECT
		department,
		ROUND(AVG(salary),2) AS avg_salary,
		ROUND(MAX(salary),2) AS max_salary,
		ROUND(MIN(salary),2) AS min_salary,
		COUNT(*) AS emp_count
	FROM employees
	GROUP BY 1
)
SELECT * ,
	CASE 
		WHEN emp_rank = 1 THEN 'Top Earner'
        ELSE 'Runner Up'
    END AS label
FROM ranked_employees
WHERE emp_rank IN (1,2);

-- Write a CTE called sale_metrics that calculates for each sale: sale_id, employee name, department, region, sale_date, amount, the running total of sales per region (ordered by date), and each sale's rank within its region by amount.
WITH sales_metrics AS(
	SELECT 
		e.name,
		s.sale_id,
		e.department,
		s.region,
		s.sale_date,
		s.amount,
		ROUND(SUM (s.amount) OVER(PARTITION BY s.region ORDER BY s.sale_date),2) AS reg_sales,
		RANK() OVER(PARTITION BY s.region ORDER BY s.amount DESC) AS reg_rank
	FROM sales s
	JOIN employees e
	ON s.emp_id = e.emp_id
	
)
SELECT * FROM sales_metrics;

-- Write a second CTE called dept_totals that sums total sales amount per department from the sales table (plain GROUP BY).
WITH dept_totals AS(
	SELECT
		e.department,
		ROUND(SUM(s.amount),2) AS total_sales
	FROM sales s 
	JOIN employees e
	ON e.emp_id = s.emp_id
	GROUP BY 1		
)
SELECT * FROM dept_totals;

-- In the outer query, join sale_metrics to employees (for department) and to dept_totals. Show for each sale: employee name, department, region, amount, regional running total, regional rank, department total sales.
WITH sales_metrics AS(
	SELECT 
		e.name,
		s.sale_id,
		e.department,
		s.region,
		s.sale_date,
		s.amount,
		ROUND(SUM (s.amount) OVER(PARTITION BY s.region ORDER BY s.sale_date),2) AS reg_sales,
		RANK() OVER(PARTITION BY s.region ORDER BY s.amount DESC) AS reg_rank
	FROM sales s
	JOIN employees e
	ON s.emp_id = e.emp_id
	
),
dept_totals AS(
	SELECT
		e.department,
		ROUND(SUM(s.amount),2) AS total_sales
	FROM sales s 
	JOIN employees e
	ON e.emp_id = s.emp_id
	GROUP BY 1		
)
SELECT 
	sm.name,
	sm.department,
	sm.region,
	sm.amount,
	sm.reg_sales,
	sm.reg_rank,
	dt.total_sales
FROM sales_metrics sm
JOIN dept_totals dt
ON sm.department = dt.department;

-- Add a column showing each sale's amount as a percentage of its department's total. Round to 1 decimal place.
WITH sales_metrics AS(
	SELECT 
		e.name,
		s.sale_id,
		e.department,
		s.region,
		s.sale_date,
		s.amount,
		ROUND(SUM (s.amount) OVER(PARTITION BY s.region ORDER BY s.sale_date),2) AS reg_sales,
		RANK() OVER(PARTITION BY s.region ORDER BY s.amount DESC) AS reg_rank
	FROM sales s
	JOIN employees e
	ON s.emp_id = e.emp_id
	
),
dept_totals AS(
	SELECT
		e.department,
		ROUND(SUM(s.amount),2) AS total_sales
	FROM sales s 
	JOIN employees e
	ON e.emp_id = s.emp_id
	GROUP BY 1		
)
SELECT 
	sm.name,
	sm.department,
	sm.region,
	sm.amount,
	sm.reg_sales,
	sm.reg_rank,
	dt.total_sales,
	    ROUND((sm.amount * 100.0 / dt.total_sales), 2) AS pct_of_dept_total
FROM sales_metrics sm
JOIN dept_totals dt
ON sm.department = dt.department;

--Order results by department, then region, then sale_date.
WITH sales_metrics AS(
	SELECT 
		e.name,
		s.sale_id,
		e.department,
		s.region,
		s.sale_date,
		s.amount,
		ROUND(SUM (s.amount) OVER(PARTITION BY s.region ORDER BY s.sale_date),2) AS reg_sales,
		RANK() OVER(PARTITION BY s.region ORDER BY s.amount DESC) AS reg_rank
	FROM sales s
	JOIN employees e
	ON s.emp_id = e.emp_id
	
),
dept_totals AS(
	SELECT
		e.department,
		ROUND(SUM(s.amount),2) AS total_sales
	FROM sales s 
	JOIN employees e
	ON e.emp_id = s.emp_id
	GROUP BY 1		
)
SELECT 
	sm.name,
	sm.department,
	sm.region,
	sm.amount,
	sm.reg_sales,
	sm.reg_rank,
	dt.total_sales,
	    ROUND((sm.amount * 100.0 / dt.total_sales), 2) AS pct_of_dept_total
FROM sales_metrics sm
JOIN dept_totals dt
ON sm.department = dt.department
ORDER BY sm.department, sm.region, sm.sale_date;