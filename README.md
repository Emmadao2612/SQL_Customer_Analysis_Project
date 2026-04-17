# Contoso Customer Analysis
## SQL + Tableau | Customer Segmentation - Cohort Analysis - Retention & Churn

---

## Overview
This project analyzes 10 years of sales data (2015-2024) for Contoso, an e-commerce company operating across 74 store locations. The goal is to understand customer behavior, retention and lifetime value to improve customer retention, maximize revenue and deliver actionable insights that marketing, sales and product teams can act on immediately.

---

## Business Questions
1. **Customer Segmentation:** Who are our most valuable customers?
2. **Cohort Analysis:** How do different customer groups generate revenue?
3. **Retention Analysis:** which customers haven't purchased recently?

---

## Analysis Approach

### 1. Customer Segmentation Analysis
- Calculate total lifetime revenue (USD-normalized)
- Categorized customers based on total lifetime value (LTV)
- Assigned customers to High, Mid, and Low-value segments
- Calculated key metrics: Total Lifetime Revenue

🖥️ Query: [1_customer_segmentation.sql](1_customer_segmentation.sql)


```sql
CASE
    WHEN total_net_revenue >= percentile_75th THEN '3 - High-Value'
    WHEN total_net_revenue >= percentile_25th AND total_net_revenue < percentile_75th THEN '2 - Mid-Value'
    ELSE '1 - Low-Value'
END AS customer_segment

```

Customers are also ranked globally by revenue using RANK() OVER()

```sql
RANK() OVER (ORDER BY total_net_revenue DESC) AS rank_by_revenue

```


**📈 Visualization:**

<img src="images/1_customer_segmentation.png" alt="Customer Segmentation Analysis" style="width: 60%; height: auto;">

📊 **Key Findings:**
- High-value segment (25% of customers) drives 66% of revenue ($135.6M)
- Mid-value segment (50% of customers) accounts for 32% of revenue ($66.4M)
- Low-value segment (25% of customers) generates only 2% of revenue ($4.3M)

💡 **Business Insights:**
- High-Value (66% revenue): Offer premium membership program to 12,372 VIP customers as losing one customer significantly impacts total revenue
- Mid-Value (32% revenue): Create upgrade paths through personalized promotions with potential $66.4M → $135.6M revenue opportunity
- Low-Value (2% revenue): Design re-engagement campaigns and price-sensitive promotions to increase purchase frequency

### 2. Cohort Analysis
- Cohorts were grouped by year of first purchase
- Tracked revenue and customer count per cohort to measure how revenue evolves over their lifecycle

🖥️ Query: [2_cohort_analysis.sql](2_cohort_analysis.sql)


```sql
SELECT DISTINCT
    customerkey,
    orderdate,
    orderdate - MIN(orderdate) OVER (PARTITION BY customerkey) AS days_since_first_purchase,
    EXTRACT(YEAR FROM MIN(orderdate) OVER (PARTITION BY customerkey)) ::integer AS cohort_year
FROM sales
WHERE orderdate IS NOT NULL

``` 

Majority of purchases are done in the first day so we will only consider the first day for the cohort analysis to provide a more accurate comparison between cohorts.

```sql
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

```

**📈 Visualization:**

<img src="images/2_cohort_analysis.png" alt="Cohort Analysis" style="width: 80%; height: auto;">

📊 **Key Findings:**
- Revenue per customer shows an alarming decreasing trend over time (65% decrease in revenue per customer from 2015 to 2024)
  - 2022-2024 cohorts are consistently performing worse than earlier cohorts
  - 2020 saw a sharp drop in new customer revenue, which is likely reflecting COVID-19 impact 
  - 2022 was the peak purchase year with 9,010 new customers but the per-customer revenue is pretty low compared to the higher number of customers
- The exponential trend line confirms the decline is accelerating - revenue per customer is falling faster in recent years than earlier ones, indicating a systemic shift not a temporary dip

💡 **Business Insights:**
- The business is on a treadmill - total revenue is maintained by acquiring new customers as existing customers do not return in meaningful numbers
- Each year's revenue is dominated by that year's new cohort. Older cohorts contribute much smaller proportions.
- The 2022-2024 pattern is particularly concerning: decreasing customer acquisition and lower per-customer value signals a change in either acquisition channel quality or market positioning 

### 3. Customer Retention Analysis
- Churn threshold is set at **180 days** ( 6 months) - appropriate for an e-commerce business where purchase cycles are shorter than retail companies.
- Identified customers at risk of churning

🖥️ Query: [3_retention_analysis.sql](3_retention_analysis.sql)

```sql
CASE
    WHEN ca.days_since_last_purchase > 180 THEN 'Churned'
    WHEN ca.days_since_last_purchase > 90 AND ca.days_since_last_purchase <= 180 THEN 'At Risk'
    ELSE 'Active'
END AS churn_status

```

Customers acquired within the last 6 months (Since the last purchase day in the data set) are excluded from the analysis as they have not had sufficient time to churn.

```sql
WITH max_date AS (
    SELECT 
        MAX(orderdate) AS dataset_end_date
    FROM sales
)
SELECT
    ca.customerkey,
    ca.total_orders,
    ROUND(ca.net_revenue::numeric, 2)           AS net_revenue,
    ca.first_purchase_date,
    ca.last_purchase_date,
    ca.days_since_last_purchase
FROM customer_activity ca  
WHERE first_purchase_date < (SELECT dataset_end_date FROM max_date) - INTERVAL '6 months'

```

**📈 Visualization:**

<img src="images/3_retention_analysis.png" alt="Retention Analysis" style="width: 80%; height: auto;">

📊 **Key Findings:**
- Cohort churn stabilizes at ~90% after 2-3 years - the vast majority of customers never return after their first year 
- Retention rates are consistently low (8-10%) across all cohorts, suggesting retention issues are systemic rather than specific to a certain year or event
- At-Risk customers (last purchase 90-180 days ago) represent a win-back opportunity - they have not yet churned byt are approaching the threshold

💡 **Business Insights:**
- Re-engage High-Value churned customers by focusing on targeted win-back campaigns rather than broad retention efforts as reactivating valuable customers may yield higher ROI than acquiring new Low-Value customers
- At-Risk customers in the High-Value segment are the most time-sensitive priority - they can still be retained if contacted within 90-180 day window
- Strengthen early engagement strategies to target the first 1-2 years with on-boarding incentives, loyalty rewards, subscription programs and personalized offers to improve long-term retention

---

## Strategic Recommendations

1. **Customer Value Optimization** (Customer Segmentation)
   - Launch VIP loyalty program for 12,372 high-value customers (66% revenue)
   - Create personalized upgrade paths for mid-value segment 
   - Design price-sensitive promotions for low-value segment to increase purchase frequency

2. **Cohort Performance Strategy** (Customer Revenue by Cohort)
   - Audit marketing channels(Social Media, Referral, Search) used during 2022-2024 cohorts to identify the root of declining per-customer value
   - Implement loyalty/subscription programs, pricing strategy or acquisition channel quality to stabilize revenue fluctuations
   - Apply successful strategies from high-spending 2016-2018 cohorts to newer customers

3. **Retention & Churn Prevention** (Customer Retention)
   - Strengthen first 1-2 year engagement with onboarding incentives, loyalty rewards and post-purchase engagement
   - Focus on targeted win-back campaigns for high-value churned customers 
   - Implement proactive intervention system for at-risk customers before they lapse such as a high-value incentive for this customer segment or triggering automated personalized recommendation emails at Day 150 based on their purchase history 

---

## Technical Details
- **Database:** PostgreSQL 
- **Analysis Tools:** PostgreSQL, PGadmin
- **Visualization:** Tableau, Gemini