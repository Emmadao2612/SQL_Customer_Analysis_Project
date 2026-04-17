-- QUERY 3: CUSTOMER RETENTION & CHURN ANALYSIS
-- Question: Which customers haven't purchased recently?
-- Logic: A customer is "churned" if their last purchase was more than 6 -12 months ago
--        relative to the dataset's most recent date. But in this case,
--        we will use 6 months as the threshold for churn as Contoso is an e-commerce company.
-- Output: Customer-level churn flag + risk score 



-- STEP 1: Anchor date = most recent order in the dataset
-- STEP 2: Customer's purchase history summary
-- STEP 3: Assign cohort year & calculate purchase frequency
-- STEP 4: Combine & classify churn status

DROP VIEW IF EXISTS customer_retention;

CREATE OR REPLACE VIEW customer_retention AS

WITH max_date AS (
    SELECT 
        MAX(orderdate) AS dataset_end_date
    FROM sales
), customer_activity AS (
    SELECT
        customerkey,
        COUNT(DISTINCT orderkey)                                      AS total_orders,
        SUM((quantity * netprice) / NULLIF(exchangerate, 0))          AS net_revenue,
        MIN(orderdate)                                                AS first_purchase_date,
        MAX(orderdate)                                                AS last_purchase_date,
        -- Recency = days since last purchase (as of dataset end date)
        (SELECT dataset_end_date FROM max_date) - MAX(orderdate)      AS days_since_last_purchase
    FROM 
        sales 
    WHERE 
        orderdate IS NOT NULL
    GROUP BY 
        customerkey
), yearly_cohort AS (
    SELECT
        customerkey,
        MIN(EXTRACT(YEAR FROM orderdate))::integer AS cohort_year
    FROM 
        sales
    WHERE 
        orderdate IS NOT NULL
    GROUP BY 
        customerkey
), customer_churn AS (
    SELECT
        ca.customerkey,
        ca.total_orders,
        ROUND(ca.net_revenue::numeric, 2)           AS net_revenue,
        ca.first_purchase_date,
        ca.last_purchase_date,
        ca.days_since_last_purchase,
        -- Churn: no purchase in last 6 months (180 days)
        CASE
            WHEN ca.days_since_last_purchase > 180 THEN 'Churned'
            WHEN ca.days_since_last_purchase > 90 AND ca.days_since_last_purchase <= 180 THEN 'At Risk'
            ELSE 'Active'
        END AS churn_status
    FROM customer_activity ca  
    WHERE first_purchase_date < (SELECT dataset_end_date FROM max_date) - INTERVAL '6 months'
)
SELECT
    cc.customerkey,
    cy.cohort_year,
    cc.total_orders,
    cc.net_revenue,
    cc.first_purchase_date,
    cc.last_purchase_date,
    cc.days_since_last_purchase,
    cc.churn_status,
    -- Average order value
    ROUND((cc.net_revenue / NULLIF(cc.total_orders, 0))::numeric, 2) AS avg_order_value
FROM customer_churn cc
    JOIN yearly_cohort cy ON cc.customerkey = cy.customerkey
ORDER BY 
    cc.net_revenue DESC,
    cy.cohort_year ASC;


SELECT 
    *
FROM 
    customer_retention
WHERE 
    churn_status = 'Churned';


WITH churn_summary AS (
    SELECT 
        cohort_year,
        churn_status,
        COUNT(*) AS num_churned_customers,
        SUM(COUNT(*)) OVER (PARTITION BY cohort_year) AS total_customers_in_cohort,
        ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY cohort_year), 2) AS status_percentage,
        ROUND(SUM(net_revenue)::numeric, 2) AS total_revenue_earned_churned,
        ROUND((SUM(net_revenue) / NULLIF(COUNT(*), 0))::numeric, 2) AS avg_revenue_per_churned_customer
    FROM 
        customer_retention
    GROUP BY 
        cohort_year,
        churn_status
)
SELECT 
    cohort_year,
    churn_status,
    num_churned_customers,
    total_customers_in_cohort,
    status_percentage,
    total_revenue_earned_churned,
    avg_revenue_per_churned_customer
FROM 
    churn_summary
WHERE 
    churn_status = 'Churned' OR churn_status = 'At Risk'
ORDER BY
    cohort_year ASC,
    churn_status;




-- Priority win-back list: churned HIGH-VALUE customers
-- This is the CRM action list — highest ROI targets first


CREATE OR REPLACE VIEW win_back_list AS

SELECT
    cr.customerkey,
    cs.full_name,
    cr.churn_status,
    cs.customer_segment,
    cr.cohort_year,
    cr.days_since_last_purchase,
    cr.last_purchase_date,
    cs.countryfull,
    cr.net_revenue,
    cr.total_orders
FROM customer_retention cr
    LEFT JOIN customer_segmentation cs ON cr.customerkey = cs.customerkey
WHERE (churn_status = 'At Risk' OR churn_status = 'Churned')
    AND customer_segment = '3 - High-Value'
ORDER BY 
    churn_status ASC,
    cr.net_revenue DESC;