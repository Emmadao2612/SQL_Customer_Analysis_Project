-- QUERY 1: CUSTOMER SEGMENTATION ANALYSIS
-- Question: Who are our most valuable customers?
-- Output: Customer-level LTV with segment label 


-- Step 1: Calculate each customer's total lifetime revenue (in USD)
-- We convert all currencies to USD using the exchange rate at time of purchase
-- Step 2: Calculate percentiles
-- Step 3: Assign segment labels based on quartile and rank customers by revenue
-- Step 4: Join back to customer table to get demographic info for further analysis in Tableau 


-- Create a view table for customer segmentation analysis
DROP VIEW IF EXISTS customer_segmentation;

CREATE OR REPLACE VIEW customer_segmentation AS

WITH customer_revenue AS (
    SELECT
        customerkey,
        SUM(quantity * netprice / NULLIF(exchangerate, 0))                   AS total_net_revenue,
        COUNT(DISTINCT orderkey)                                             AS total_orders,
        MIN(orderdate)                                                       AS first_purchase_date,
        MAX(orderdate)                                                       AS last_purchase_date,
        (MAX(orderdate) - MIN(orderdate))                                    AS customer_lifespan_days,
        EXTRACT(YEAR FROM MIN(orderdate))::INTEGER                           AS cohort_year
    FROM sales 
    WHERE orderdate IS NOT NULL
    GROUP BY 
        customerkey 
), customer_percentiles AS (
    SELECT
        percentile_cont(0.25) WITHIN GROUP (ORDER BY total_net_revenue) AS percentile_25th,
        percentile_cont(0.75) WITHIN GROUP (ORDER BY total_net_revenue) AS percentile_75th
    FROM customer_revenue
), customer_segments AS (
    SELECT
        customerkey,
        total_net_revenue,
        total_orders,
        first_purchase_date,
        last_purchase_date,
        customer_lifespan_days,
        cohort_year,
        CASE
            WHEN total_net_revenue >= percentile_75th THEN '3 - High-Value'
            WHEN total_net_revenue >= percentile_25th AND total_net_revenue < percentile_75th THEN '2 - Mid-Value'
            ELSE '1 - Low-Value'
        END AS customer_segment,
        RANK() OVER (ORDER BY total_net_revenue DESC) AS rank_by_revenue
    FROM 
        customer_revenue, 
        customer_percentiles
)
SELECT
    cs.*,
    CONCAT(TRIM(c.givenname), ' ', TRIM(c.surname)) AS full_name,
    c.gender,
    c.age,
    c.occupation,  
    c.countryfull,
    c.city,
    c.state,
    c.continent
FROM customer_segments cs
JOIN customer c ON cs.customerkey = c.customerkey;

SELECT * FROM customer_segmentation;

SELECT
    customer_segment,
    COUNT(DISTINCT customerkey)                                                 AS num_customers,
    ROUND((100*COUNT(DISTINCT customerkey)/ (SUM(COUNT(DISTINCT customerkey)) OVER ()))::numeric, 2) AS percentage_of_customers,
    ROUND(SUM(total_net_revenue)::numeric, 2)                                                      AS total_ltv,
    ROUND((100*SUM(total_net_revenue) / (SUM(SUM(total_net_revenue)) OVER ()))::numeric, 2) 
                                                                                AS percentage_of_total_ltv,
    ROUND((SUM(total_net_revenue) / COUNT(DISTINCT customerkey))::numeric, 2)   AS avg_ltv
FROM 
    customer_segmentation
GROUP BY 
    customer_segment
ORDER BY 
    customer_segment;
