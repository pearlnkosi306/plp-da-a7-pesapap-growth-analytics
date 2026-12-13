-- PesaPap Growth Analytics (SQLite). Each "-- Q:" line states the business question the query answers.
-- Tables: users(PK user_id) | transactions(PK txn_id, FK user_id) | experiment(PK/FK user_id)

-- Q: SETUP. Which transactions are valid? (keep only those dated on or after the user's signup date)
CREATE VIEW clean_txns AS
SELECT t.txn_id, t.user_id, t.txn_date, t.product, t.amount
FROM transactions AS t JOIN users AS u ON u.user_id = t.user_id
WHERE t.txn_date >= u.signup_date;

-- Q: VALIDATION. Are there transactions dated before the user signed up, and how big is the problem?
SELECT COUNT(*) AS total_txns,
       SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END) AS txns_before_signup,
       ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END) / COUNT(*), 2) AS pct_txns,
       COUNT(DISTINCT CASE WHEN t.txn_date < u.signup_date THEN t.user_id END) AS users_affected,
       ROUND(SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END), 0) AS kes_before_signup,
       ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END) / SUM(t.amount), 2) AS pct_value,
       MAX(julianday(u.signup_date) - julianday(t.txn_date)) AS max_days_before
FROM transactions AS t JOIN users AS u ON u.user_id = t.user_id;

-- Q: (a) How many users are in each county, and how do they split by acquisition channel?
SELECT county, COUNT(*) AS users,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM users), 1) AS pct_users,
       SUM(acquisition_channel = 'Referral') AS referral, SUM(acquisition_channel = 'Social') AS social,
       SUM(acquisition_channel = 'Agent') AS agent, SUM(acquisition_channel = 'Search') AS search
FROM users GROUP BY county ORDER BY users DESC;

-- Q: (b) Which products drive the most transaction value, and what is a typical transaction?
SELECT product, COUNT(*) AS txns, ROUND(SUM(amount), 0) AS gmv_kes,
       ROUND(100.0 * SUM(amount) / (SELECT SUM(amount) FROM clean_txns), 1) AS pct_gmv,
       ROUND(AVG(amount), 0) AS avg_txn_kes
FROM clean_txns GROUP BY product ORDER BY gmv_kes DESC;

-- Q: (c) How many distinct users transact each month and how much value do they move (MAU and GMV)?
SELECT strftime('%Y-%m', txn_date) AS month, COUNT(DISTINCT user_id) AS mau, COUNT(*) AS txns,
       ROUND(SUM(amount), 0) AS gmv_kes, ROUND(1.0 * COUNT(*) / COUNT(DISTINCT user_id), 2) AS txns_per_user
FROM clean_txns GROUP BY month ORDER BY month;

-- Q: (d) Which acquisition channel activates the most users and yields the most value per user?
SELECT u.acquisition_channel AS channel, COUNT(DISTINCT u.user_id) AS users,
       COUNT(DISTINCT c.user_id) AS activated,
       ROUND(100.0 * COUNT(DISTINCT c.user_id) / COUNT(DISTINCT u.user_id), 1) AS activation_pct,
       ROUND(COALESCE(SUM(c.amount), 0), 0) AS gmv_kes,
       ROUND(COALESCE(SUM(c.amount), 0) / COUNT(DISTINCT u.user_id), 0) AS gmv_per_user
FROM users AS u LEFT JOIN clean_txns AS c ON c.user_id = u.user_id
GROUP BY u.acquisition_channel ORDER BY gmv_per_user DESC;

-- Q: (e) Which counties generate the most value per registered user?
SELECT u.county, COUNT(DISTINCT u.user_id) AS users, COUNT(c.txn_id) AS txns,
       ROUND(COALESCE(SUM(c.amount), 0), 0) AS gmv_kes,
       ROUND(COALESCE(SUM(c.amount), 0) / COUNT(DISTINCT u.user_id), 0) AS gmv_per_user,
       RANK() OVER (ORDER BY COALESCE(SUM(c.amount), 0) / COUNT(DISTINCT u.user_id) DESC) AS rnk
FROM users AS u LEFT JOIN clean_txns AS c ON c.user_id = u.user_id
GROUP BY u.county ORDER BY rnk;

-- Q: (f) Who are the 10 most valuable users among those with at least 8 valid transactions?
SELECT c.user_id, u.county, u.acquisition_channel AS channel, COUNT(*) AS txns,
       ROUND(SUM(c.amount), 0) AS gmv_kes, MAX(c.txn_date) AS last_txn
FROM clean_txns AS c JOIN users AS u ON u.user_id = c.user_id
GROUP BY c.user_id, u.county, u.acquisition_channel
HAVING COUNT(*) >= 8 ORDER BY gmv_kes DESC LIMIT 10;

-- Q: (g) How does GMV change month over month, and is each month growing, flat or declining? (CTE + LAG + CASE WHEN)
WITH monthly AS (
    SELECT strftime('%Y-%m', txn_date) AS month, SUM(amount) AS gmv FROM clean_txns GROUP BY month
), with_prev AS (
    SELECT month, gmv, LAG(gmv) OVER (ORDER BY month) AS prev_gmv FROM monthly
)
SELECT month, ROUND(gmv, 0) AS gmv_kes, ROUND(prev_gmv, 0) AS prev_gmv_kes,
       ROUND(100.0 * (gmv - prev_gmv) / prev_gmv, 1) AS mom_pct,
       CASE WHEN prev_gmv IS NULL THEN 'First month'
            WHEN (gmv - prev_gmv) / prev_gmv >  0.05 THEN 'Growing'
            WHEN (gmv - prev_gmv) / prev_gmv < -0.05 THEN 'Declining'
            ELSE 'Flat (within 5%)' END AS trend
FROM with_prev ORDER BY month;

-- Q: (h) How quickly do repeat users return? Group users by average days between transactions. (CTE + LAG + CASE WHEN)
WITH gaps AS (
    SELECT user_id, julianday(txn_date) - julianday(LAG(txn_date) OVER (PARTITION BY user_id ORDER BY txn_date, txn_id)) AS gap
    FROM clean_txns
), per_user AS (
    SELECT user_id, AVG(gap) AS avg_gap FROM gaps WHERE gap IS NOT NULL GROUP BY user_id
)
SELECT CASE WHEN avg_gap <= 15 THEN '1 Frequent (<=15 days)' WHEN avg_gap <= 30 THEN '2 Regular (16-30)'
            WHEN avg_gap <= 60 THEN '3 Occasional (31-60)' ELSE '4 Rare (>60)' END AS behaviour,
       COUNT(*) AS users, ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM per_user), 1) AS pct_repeat_users,
       ROUND(AVG(avg_gap), 1) AS mean_gap_days
FROM per_user GROUP BY behaviour ORDER BY behaviour;
