-- =====================================================================
-- PesaPap Growth Analytics: SQL queries (SQLite dialect)
-- Tables: users(user_id PK), transactions(txn_id PK, user_id FK),
--         experiment(user_id PK/FK)
-- Run order matters: the SETUP view is used by queries a to h.
-- Each query below is preceded by a "-- Q:" line stating the business
-- question it answers. The notebook splits this file on those markers.
-- =====================================================================

-- Q: SETUP. Which transactions are analytically valid? (Keeps only transactions dated on or after the user's signup date, see the validation query below)
CREATE VIEW clean_txns AS
SELECT t.txn_id, t.user_id, t.txn_date, t.product, t.amount
FROM transactions AS t
JOIN users        AS u ON u.user_id = t.user_id
WHERE t.txn_date >= u.signup_date;

-- Q: VALIDATION. Are there transactions dated before the user signed up, and how big is the problem?
SELECT
    COUNT(*)                                                     AS total_txns,
    SUM(CASE WHEN t.txn_date <  u.signup_date THEN 1 ELSE 0 END) AS txns_before_signup,
    ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END)
          / COUNT(*), 2)                                         AS pct_txns_before_signup,
    COUNT(DISTINCT CASE WHEN t.txn_date < u.signup_date
                        THEN t.user_id END)                      AS users_affected,
    ROUND(SUM(CASE WHEN t.txn_date < u.signup_date
                   THEN t.amount ELSE 0 END), 0)                 AS value_before_signup_kes,
    ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END)
          / SUM(t.amount), 2)                                    AS pct_value_before_signup,
    MAX(julianday(u.signup_date) - julianday(t.txn_date))        AS max_days_before_signup
FROM transactions AS t
JOIN users        AS u ON u.user_id = t.user_id;

-- Q: (a) How many users do we have in each county, and what share comes from each acquisition channel?
SELECT
    county,
    COUNT(*)                                                           AS users,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM users), 1)          AS pct_of_users,
    SUM(CASE WHEN acquisition_channel = 'Referral' THEN 1 ELSE 0 END)  AS referral,
    SUM(CASE WHEN acquisition_channel = 'Social'   THEN 1 ELSE 0 END)  AS social,
    SUM(CASE WHEN acquisition_channel = 'Agent'    THEN 1 ELSE 0 END)  AS agent,
    SUM(CASE WHEN acquisition_channel = 'Search'   THEN 1 ELSE 0 END)  AS search
FROM users
GROUP BY county
ORDER BY users DESC;

-- Q: (b) Which products drive the most transaction value, and how big is a typical transaction?
SELECT
    product,
    COUNT(*)                                                           AS txns,
    ROUND(SUM(amount), 0)                                              AS gmv_kes,
    ROUND(100.0 * SUM(amount) / (SELECT SUM(amount) FROM clean_txns), 1) AS pct_of_gmv,
    ROUND(AVG(amount), 0)                                              AS avg_txn_kes
FROM clean_txns
GROUP BY product
ORDER BY gmv_kes DESC;

-- Q: (c) How many distinct users transact each month and how much value do they move? (monthly active users and GMV)
SELECT
    strftime('%Y-%m', txn_date)       AS month,
    COUNT(DISTINCT user_id)           AS monthly_active_users,
    COUNT(*)                          AS txns,
    ROUND(SUM(amount), 0)             AS gmv_kes,
    ROUND(1.0 * COUNT(*) / COUNT(DISTINCT user_id), 2) AS txns_per_active_user
FROM clean_txns
GROUP BY strftime('%Y-%m', txn_date)
ORDER BY month;

-- Q: (d) Which acquisition channel activates the most users, and which produces the most value per user? (activation = at least one valid transaction)
SELECT
    u.acquisition_channel                                   AS channel,
    COUNT(DISTINCT u.user_id)                               AS users,
    COUNT(DISTINCT c.user_id)                               AS activated_users,
    ROUND(100.0 * COUNT(DISTINCT c.user_id)
          / COUNT(DISTINCT u.user_id), 1)                   AS activation_rate_pct,
    ROUND(COALESCE(SUM(c.amount), 0), 0)                    AS gmv_kes,
    ROUND(COALESCE(SUM(c.amount), 0) * 1.0
          / COUNT(DISTINCT u.user_id), 0)                   AS gmv_per_user_kes
FROM users AS u
LEFT JOIN clean_txns AS c ON c.user_id = u.user_id
GROUP BY u.acquisition_channel
ORDER BY gmv_per_user_kes DESC;

-- Q: (e) Which counties generate the most value per registered user?
SELECT
    u.county,
    COUNT(DISTINCT u.user_id)                         AS users,
    COUNT(c.txn_id)                                   AS txns,
    ROUND(COALESCE(SUM(c.amount), 0), 0)              AS gmv_kes,
    ROUND(COALESCE(SUM(c.amount), 0) * 1.0
          / COUNT(DISTINCT u.user_id), 0)             AS gmv_per_user_kes,
    RANK() OVER (ORDER BY COALESCE(SUM(c.amount), 0) * 1.0
                          / COUNT(DISTINCT u.user_id) DESC) AS rank_by_gmv_per_user
FROM users AS u
LEFT JOIN clean_txns AS c ON c.user_id = u.user_id
GROUP BY u.county
ORDER BY rank_by_gmv_per_user;

-- Q: (f) Who are our 10 most valuable users, and which of them are heavy repeat users? (at least 8 valid transactions)
SELECT
    c.user_id,
    u.county,
    u.acquisition_channel                AS channel,
    COUNT(*)                             AS txns,
    ROUND(SUM(c.amount), 0)              AS gmv_kes,
    MAX(c.txn_date)                      AS last_txn_date
FROM clean_txns AS c
JOIN users      AS u ON u.user_id = c.user_id
GROUP BY c.user_id, u.county, u.acquisition_channel
HAVING COUNT(*) >= 8
ORDER BY gmv_kes DESC
LIMIT 10;

-- Q: (g) How is monthly GMV trending month over month, and is each month growing, flat or declining? (CTE + LAG + CASE WHEN)
WITH monthly AS (
    SELECT strftime('%Y-%m', txn_date) AS month,
           SUM(amount)                 AS gmv
    FROM clean_txns
    GROUP BY strftime('%Y-%m', txn_date)
),
with_prev AS (
    SELECT month,
           gmv,
           LAG(gmv) OVER (ORDER BY month) AS prev_gmv
    FROM monthly
)
SELECT
    month,
    ROUND(gmv, 0)                                            AS gmv_kes,
    ROUND(prev_gmv, 0)                                       AS prev_month_gmv_kes,
    ROUND(100.0 * (gmv - prev_gmv) / prev_gmv, 1)            AS mom_growth_pct,
    CASE
        WHEN prev_gmv IS NULL                    THEN 'First month'
        WHEN (gmv - prev_gmv) / prev_gmv >  0.05 THEN 'Growing'
        WHEN (gmv - prev_gmv) / prev_gmv < -0.05 THEN 'Declining'
        ELSE 'Flat (within 5%)'
    END                                                      AS trend
FROM with_prev
ORDER BY month;

-- Q: (h) How quickly do users come back? Classify each repeat user by their average days between transactions. (CTE + LAG + CASE WHEN)
WITH gaps AS (
    SELECT
        user_id,
        txn_date,
        julianday(txn_date)
          - julianday(LAG(txn_date) OVER (PARTITION BY user_id
                                          ORDER BY txn_date, txn_id)) AS days_since_prev
    FROM clean_txns
),
per_user AS (
    SELECT user_id,
           COUNT(days_since_prev)  AS repeat_gaps,
           AVG(days_since_prev)    AS avg_gap_days
    FROM gaps
    WHERE days_since_prev IS NOT NULL
    GROUP BY user_id
)
SELECT
    CASE
        WHEN avg_gap_days <= 15 THEN '1. Frequent (avg gap <= 15 days)'
        WHEN avg_gap_days <= 30 THEN '2. Regular (16-30 days)'
        WHEN avg_gap_days <= 60 THEN '3. Occasional (31-60 days)'
        ELSE                         '4. Rare (> 60 days)'
    END                              AS repeat_behaviour,
    COUNT(*)                         AS users,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM per_user), 1) AS pct_of_repeat_users,
    ROUND(AVG(avg_gap_days), 1)      AS mean_gap_days
FROM per_user
GROUP BY repeat_behaviour
ORDER BY repeat_behaviour;
