-- QUERY 2: COHORT ANALYSIS
-- Question: How do different customer groups generate revenue over time?
-- Cohort year = Year of customer's first purchase
-- Output: Revenue and customer count per cohort per year 


-- STEP 1: Identify each customer's cohort (year of first purchase)
-- STEP 2: Calculate revenue per customer per calendar year (normalized to USD)
-- STEP 3: Join to get cohort_year alongside each purchase year
-- STEP 4: Aggregate by cohort_year + purchase_year for Tableau


DROP VIEW IF EXISTS cohort_analysis;

CREATE OR REPLACE VIEW cohort_analysis AS

WITH yearly_cohort AS (
    SELECT DISTINCT
        customerkey,
        orderdate,
        orderdate - MIN(orderdate) OVER (PARTITION BY customerkey) AS days_since_first_purchase,
        EXTRACT(YEAR FROM MIN(orderdate) OVER (PARTITION BY customerkey)) ::integer AS cohort_year
    FROM sales
    WHERE orderdate IS NOT NULL
), customer_revenue AS (
    SELECT
        customerkey,
        EXTRACT(YEAR FROM orderdate)::integer AS purchase_year,
        SUM((quantity * netprice) / NULLIF(exchangerate, 0)) AS net_revenue
    FROM sales
    WHERE orderdate IS NOT NULL
    GROUP BY 
        customerkey,
        EXTRACT(YEAR FROM orderdate)
), revenue_cohort AS (
    SELECT
        yc.cohort_year,
        yc.days_since_first_purchase,
        cr.purchase_year,
        yc.customerkey,
        cr.net_revenue
    FROM yearly_cohort yc
    JOIN customer_revenue cr ON yc.customerkey = cr.customerkey
        AND EXTRACT(YEAR FROM yc.orderdate) = cr.purchase_year
)
SELECT
    cohort_year,
    days_since_first_purchase,
    purchase_year,
    COUNT(DISTINCT customerkey) AS num_customers,
    ROUND(SUM(net_revenue)::numeric, 2) AS total_revenue,
    ROUND((SUM(net_revenue) / NULLIF(COUNT(DISTINCT customerkey), 0))::numeric, 2) AS revenue_per_customer
FROM revenue_cohort
GROUP BY 
    cohort_year,
    days_since_first_purchase,
    purchase_year
ORDER BY
    cohort_year,
    purchase_year;


-- Revenue Per Customer by Purchase Year for Each Cohort
SELECT *
FROM cohort_analysis;


-- Customer Average Spend by Cohort Year
SELECT
    cohort_year,
    ROUND(SUM(total_net_revenue)::numeric, 2) AS total_revenue_by_cohort_year,
    COUNT(DISTINCT customerkey) AS total_customers_by_cohort_year,
    ROUND((SUM(total_net_revenue) / NULLIF(COUNT(DISTINCT customerkey), 0))::numeric, 2) AS avg_revenue_by_cohort_year
FROM
    customer_segmentation
GROUP BY
    cohort_year
ORDER BY
    cohort_year;



-- Adjust the analysis to account for the time factor to provide a more accurate comparison between cohorts, 
-- as the older cohorts may have more customers and higher revenue due to having more time to make purchases.

WITH revenue_by_day AS (
    SELECT
        days_since_first_purchase,
        SUM(total_revenue) AS total_revenue_by_day
    FROM
        cohort_analysis
    GROUP BY
        days_since_first_purchase
)
SELECT
    days_since_first_purchase,
    total_revenue_by_day/ SUM(total_revenue_by_day) OVER () * 100 AS pct_of_total_revenue,
    SUM(total_revenue_by_day) OVER (ORDER BY days_since_first_purchase) / 
            SUM(total_revenue_by_day) OVER () * 100 AS cumulative_pct
FROM
    revenue_by_day
ORDER BY
    days_since_first_purchase;

-- Plot the revenue distribution over time since the first purchase 
-- to visualize how the revenue evolves over time for each cohort.
-- Majority of purchases are done in the first day so we will only consider 
-- the first day for the cohort analysis to provide a more accurate comparison between cohorts.


-- Customer Revenue by First Purchase Year (Adjusted for Time in Market)
SELECT
    cohort_year,
    SUM(total_revenue) AS total_revenue,
    SUM(num_customers) AS num_customers,
    ROUND(SUM(total_revenue) / NULLIF(SUM(num_customers), 0), 2) AS revenue_per_customer
FROM
    cohort_analysis
WHERE
    days_since_first_purchase = 0
GROUP BY
    cohort_year;

-- The result is more representative of the actual value of each cohort, 
-- as it focuses on the initial purchase behavior of customers, 
-- which is a critical factor in understanding customer value and retention.


-- We can also look at the monthly revenue over time to see how the revenue evolves over time 
-- and how the total customers correlate with the revenue trends. 
-- This can help identify any seasonal patterns or trends in customer behavior.


CREATE OR REPLACE VIEW monthly_trend AS

SELECT
    DATE_TRUNC('month', orderdate)::DATE                                    AS year_month,
    ROUND(SUM((quantity * netprice) / NULLIF(exchangerate, 0))::numeric, 2) AS total_revenue,
    COUNT(DISTINCT customerkey)                                             AS total_customers,
    ROUND((SUM((quantity * netprice) / NULLIF(exchangerate, 0)) /
           NULLIF(COUNT(DISTINCT customerkey), 0))::numeric, 2)            AS revenue_per_customer
FROM 
    sales
WHERE 
    orderdate IS NOT NULL
GROUP BY 
    DATE_TRUNC('month', orderdate)::DATE
ORDER BY 
    year_month;

-- Plot the monthly revenue and total customers over time to visualize the trends 
-- and patterns in customer behavior and revenue generation.
-- We found out that there is a large gap in 2022-2024 which is the higher number of customers
-- but the revenue is not increasing as much as the number of customers, 
-- which indicates that there might be a change in customer behavior 
-- or market conditions that is affecting the revenue generation.
-- It also explains revenue per customer in that period is decreasing even after we adjust for time in market,
-- which could be a sign of lower customer value or product issues that need to be addressed 
-- to improve customer retention and revenue generation.
