-- ============================================================
-- TELECOM CHURN ANALYTICS — SQL SCHEMA + KPI QUERIES
-- ============================================================

-- ============================================================
-- SCHEMA
-- ============================================================

CREATE TABLE customers (
    customer_id     VARCHAR(20) PRIMARY KEY,
    gender          VARCHAR(10),
    senior_citizen  TINYINT,
    partner         VARCHAR(5),
    dependents      VARCHAR(5),
    tenure          INT
);

CREATE TABLE subscriptions (
    customer_id     VARCHAR(20) PRIMARY KEY,
    contract        VARCHAR(20),
    paperless       VARCHAR(5),
    payment_method  VARCHAR(30),
    churn           VARCHAR(5),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE billing (
    customer_id     VARCHAR(20) PRIMARY KEY,
    monthly_charges DECIMAL(8,2),
    total_charges   DECIMAL(10,2),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE services (
    customer_id         VARCHAR(20) PRIMARY KEY,
    phone_service       VARCHAR(20),
    multiple_lines      VARCHAR(20),
    internet_service    VARCHAR(20),
    online_security     VARCHAR(20),
    online_backup       VARCHAR(20),
    device_protection   VARCHAR(20),
    tech_support        VARCHAR(20),
    streaming_tv        VARCHAR(20),
    streaming_movies    VARCHAR(20),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);


-- ============================================================
-- QUERY 1: OVERALL CHURN RATE
-- ============================================================
WITH churn_counts AS (
    SELECT
        COUNT(*)                                        AS total_customers,
        SUM(CASE WHEN churn = 'Yes' THEN 1 ELSE 0 END) AS churned_customers
    FROM subscriptions
)
SELECT
    total_customers,
    churned_customers,
    ROUND(churned_customers * 100.0 / total_customers, 2) AS churn_rate_pct
FROM churn_counts;


-- ============================================================
-- QUERY 2: CHURN BY CONTRACT TYPE
-- ============================================================
SELECT
    s.contract,
    COUNT(*)                                                    AS total,
    SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END)           AS churned,
    ROUND(
        SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    )                                                           AS churn_rate_pct,
    ROUND(AVG(b.monthly_charges), 2)                            AS avg_monthly_charge
FROM subscriptions s
JOIN billing b ON s.customer_id = b.customer_id
GROUP BY s.contract
ORDER BY churn_rate_pct DESC;


-- ============================================================
-- QUERY 3: CHURN BY PAYMENT METHOD
-- ============================================================
SELECT
    s.payment_method,
    COUNT(*)                                                    AS total,
    SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END)           AS churned,
    ROUND(
        SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    )                                                           AS churn_rate_pct
FROM subscriptions s
GROUP BY s.payment_method
ORDER BY churn_rate_pct DESC;


-- ============================================================
-- QUERY 4: CHURN BY TENURE SEGMENT
-- ============================================================
WITH tenure_segments AS (
    SELECT
        c.customer_id,
        s.churn,
        b.monthly_charges,
        CASE
            WHEN c.tenure BETWEEN 0  AND 12 THEN '0-12 months'
            WHEN c.tenure BETWEEN 13 AND 24 THEN '13-24 months'
            WHEN c.tenure BETWEEN 25 AND 48 THEN '25-48 months'
            ELSE '49-72 months'
        END AS tenure_bucket
    FROM customers c
    JOIN subscriptions s ON c.customer_id = s.customer_id
    JOIN billing b ON c.customer_id = b.customer_id
)
SELECT
    tenure_bucket,
    COUNT(*)                                                    AS total,
    SUM(CASE WHEN churn = 'Yes' THEN 1 ELSE 0 END)             AS churned,
    ROUND(
        SUM(CASE WHEN churn = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    )                                                           AS churn_rate_pct,
    ROUND(AVG(monthly_charges), 2)                             AS avg_monthly_charge
FROM tenure_segments
GROUP BY tenure_bucket
ORDER BY
    CASE tenure_bucket
        WHEN '0-12 months'   THEN 1
        WHEN '13-24 months'  THEN 2
        WHEN '25-48 months'  THEN 3
        ELSE 4
    END;


-- ============================================================
-- QUERY 5: HIGH RISK CUSTOMERS (Top candidates for retention)
-- ============================================================
WITH risk_scores AS (
    SELECT
        c.customer_id,
        c.tenure,
        s.contract,
        s.payment_method,
        s.churn,
        b.monthly_charges,
        b.total_charges,
        -- Risk score components
        (1 - (c.tenure / 72.0))                                                         AS tenure_risk,
        CASE s.contract
            WHEN 'Month-to-month' THEN 1.0
            WHEN 'One year'       THEN 0.5
            ELSE 0.0
        END                                                                              AS contract_risk,
        (b.monthly_charges / 118.75)                                                     AS charge_risk,
        ROUND(
            (1 - (c.tenure / 72.0)) * 35
            + CASE s.contract
                WHEN 'Month-to-month' THEN 1.0
                WHEN 'One year'       THEN 0.5
                ELSE 0.0 END * 30
            + (b.monthly_charges / 118.75) * 20
            + 15,  -- service component placeholder
            2
        )                                                                                AS risk_score
    FROM customers c
    JOIN subscriptions s ON c.customer_id = s.customer_id
    JOIN billing b ON c.customer_id = b.customer_id
    WHERE s.churn = 'No'  -- active customers only
)
SELECT
    customer_id,
    tenure,
    contract,
    payment_method,
    monthly_charges,
    risk_score
FROM risk_scores
WHERE risk_score >= 66
ORDER BY risk_score DESC
LIMIT 100;


-- ============================================================
-- QUERY 6: REVENUE AT RISK
-- ============================================================
WITH churned AS (
    SELECT
        b.monthly_charges,
        b.total_charges,
        s.contract,
        s.payment_method,
        c.tenure
    FROM subscriptions s
    JOIN billing b ON s.customer_id = b.customer_id
    JOIN customers c ON s.customer_id = c.customer_id
    WHERE s.churn = 'Yes'
)
SELECT
    COUNT(*)                            AS churned_customers,
    ROUND(SUM(monthly_charges), 2)      AS monthly_revenue_lost,
    ROUND(SUM(monthly_charges) * 12, 2) AS annual_revenue_lost,
    ROUND(AVG(monthly_charges), 2)      AS avg_monthly_per_churner,
    ROUND(AVG(total_charges), 2)        AS avg_ltv_per_churner
FROM churned;


-- ============================================================
-- QUERY 7: MONTHLY CHURN TREND (by tenure cohort as proxy)
-- ============================================================
WITH monthly_cohorts AS (
    SELECT
        c.tenure AS months_active,
        COUNT(*)                                                    AS customers_at_month,
        SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END)           AS churned
    FROM customers c
    JOIN subscriptions s ON c.customer_id = s.customer_id
    GROUP BY c.tenure
),
running_totals AS (
    SELECT
        months_active,
        customers_at_month,
        churned,
        ROUND(churned * 100.0 / customers_at_month, 2) AS monthly_churn_rate,
        SUM(churned) OVER (ORDER BY months_active)     AS cumulative_churn
    FROM monthly_cohorts
)
SELECT *
FROM running_totals
ORDER BY months_active;


-- ============================================================
-- QUERY 8: CHURN BY INTERNET SERVICE TYPE
-- ============================================================
SELECT
    sv.internet_service,
    COUNT(*)                                                    AS total,
    SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END)           AS churned,
    ROUND(
        SUM(CASE WHEN s.churn = 'Yes' THEN 1 ELSE 0 END) * 100.0 / COUNT(*),
        2
    )                                                           AS churn_rate_pct,
    ROUND(AVG(b.monthly_charges), 2)                            AS avg_monthly_charge
FROM services sv
JOIN subscriptions s ON sv.customer_id = s.customer_id
JOIN billing b ON sv.customer_id = b.customer_id
GROUP BY sv.internet_service
ORDER BY churn_rate_pct DESC;


-- ============================================================
-- QUERY 9: CUSTOMER LIFETIME VALUE (CLV)
-- ============================================================
WITH clv_calc AS (
    SELECT
        c.customer_id,
        c.tenure,
        s.contract,
        s.churn,
        b.monthly_charges,
        b.total_charges,
        -- Simple CLV: actual spend + projected future value
        b.total_charges AS realized_value,
        CASE
            WHEN s.churn = 'No' THEN b.monthly_charges * (72 - c.tenure)
            ELSE 0
        END             AS projected_future_value,
        b.total_charges + CASE
            WHEN s.churn = 'No' THEN b.monthly_charges * (72 - c.tenure)
            ELSE 0
        END             AS estimated_clv
    FROM customers c
    JOIN subscriptions s ON c.customer_id = s.customer_id
    JOIN billing b ON c.customer_id = b.customer_id
)
SELECT
    contract,
    churn,
    COUNT(*)                                AS customers,
    ROUND(AVG(monthly_charges), 2)          AS avg_monthly,
    ROUND(AVG(realized_value), 2)           AS avg_realized_clv,
    ROUND(AVG(projected_future_value), 2)   AS avg_future_clv,
    ROUND(AVG(estimated_clv), 2)            AS avg_total_clv,
    ROUND(SUM(estimated_clv), 2)            AS total_clv_pool
FROM clv_calc
GROUP BY contract, churn
ORDER BY contract, churn;


-- ============================================================
-- QUERY 10: RETENTION OPPORTUNITIES (Active high-risk with value)
-- ============================================================
WITH scored AS (
    SELECT
        c.customer_id,
        c.tenure,
        s.contract,
        s.payment_method,
        b.monthly_charges,
        b.monthly_charges * (72 - c.tenure)    AS projected_revenue,
        -- Risk score
        ROUND(
            (1 - c.tenure / 72.0) * 35
            + CASE s.contract
                WHEN 'Month-to-month' THEN 30
                WHEN 'One year'       THEN 15
                ELSE 0 END
            + (b.monthly_charges / 118.75) * 20
            + 15,
            2
        ) AS risk_score
    FROM customers c
    JOIN subscriptions s ON c.customer_id = s.customer_id
    JOIN billing b ON c.customer_id = b.customer_id
    WHERE s.churn = 'No'
),
prioritized AS (
    SELECT
        *,
        RANK() OVER (ORDER BY projected_revenue DESC) AS value_rank,
        RANK() OVER (ORDER BY risk_score DESC)         AS risk_rank
    FROM scored
    WHERE risk_score >= 50
)
SELECT
    customer_id,
    tenure,
    contract,
    payment_method,
    monthly_charges,
    ROUND(projected_revenue, 2) AS projected_revenue,
    risk_score,
    value_rank,
    risk_rank,
    ROUND((value_rank + risk_rank) / 2.0, 0) AS priority_score
FROM prioritized
ORDER BY priority_score
LIMIT 200;
