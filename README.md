# PesaPap Growth Analytics

**Author:** Buhle Pearl Nkosi · PLP Data Analytics (Week 5 assignment)

## Project summary
PesaPap is a Kenyan digital-payments start-up. The growth team needs a clear view of performance and a decision on an onboarding experiment (group B saw a simplified sign-up screen). This project:

1. Builds a SQLite database (`pesapap.db`) from three generated CSVs.
2. Validates the data and finds a **signup-date issue**: 3,737 of 12,000 transactions (31.1%, KES 5.0M) are dated *before* the user signed up. They are excluded from all KPIs through the view `clean_txns`.
3. Answers eight business questions (a–h) in SQL, including month-over-month growth and repeat-behaviour queries using a CTE, `CASE WHEN` and `LAG`.
4. Produces a KPI scorecard with a metric dictionary, RFM segments and a cohort retention table (incomplete cells flagged).
5. Analyses the onboarding experiment: hypotheses, group-balance check, conversion rates, relative lift, chi-square test and 95% confidence interval.

## Headline recommendation
**Roll out the simplified sign-up screen.** Conversion rose from 10.5% to 13.8% (+3.3 percentage points, a 32% relative lift; 95% CI +1.0 to +5.7 points; chi-square p = 0.0052). At about 750 sign-ups a month that is roughly 25 extra converted users monthly (about 8 on the cautious estimate). Confirm that random assignment was sound (the group split of 1,443 vs 1,557 is slightly uneven, p = 0.037) and monitor weekly after launch. See `reports/growth_memo.md`.

## Tables
| Table | Primary key | Foreign key | Description |
|---|---|---|---|
| `users` | `user_id` | none | 3,000 registered users: `signup_date`, `county`, `acquisition_channel`. |
| `transactions` | `txn_id` | `user_id` references `users(user_id)` | 12,000 payments: `txn_date`, `product` (Airtime, Bill Pay, Send Money, Merchant Pay), `amount` in KES. |
| `experiment` | `user_id` | `user_id` references `users(user_id)` | One row per user: `group` (A control, B simplified screen) and `converted` (0 or 1). |
| `clean_txns` (view) | n/a | n/a | `transactions` restricted to rows dated on or after the user's signup date. |

Relationships: `users` 1 → many `transactions`; `users` 1 → 1 `experiment`.

## Repository contents
| Path | Purpose |
|---|---|
| `generate_data.py` | PesaPap data generator (seed 77) that writes `users.csv`, `transactions.csv`, `experiment.csv`. |
| `sql/queries.sql` | Validation query and questions a–h, each preceded by a comment with the business question. |
| `pesapap_analysis.ipynb` | Builds `pesapap.db`, runs every query with `pd.read_sql`, KPI scorecard, RFM, cohorts, experiment analysis. |
| `reports/growth_memo.md` | One-page memo: Result, Impact, Recommendation, Caveats. |
| `requirements.txt` | pandas, numpy, scipy. |

## How to run
```bash
pip install -r requirements.txt
python generate_data.py          # creates the three CSV files (seed 77)
jupyter notebook pesapap_analysis.ipynb   # then Kernel -> Restart & Run All
```
In Google Colab, upload the repository files, open `pesapap_analysis.ipynb` and choose Runtime → Run all. The notebook regenerates the CSVs if they are missing and rebuilds `pesapap.db` each run. The `.db` and `.csv` files are git-ignored.

## Assumptions
- The brief did not give the wording of questions a–h, so I wrote eight business questions (users by county and channel, product mix, monthly active users, channel activation, county value per user, top users, MoM GMV trend, repeat behaviour).
- "Converted" in the experiment is not defined in the data and is not linked to transactions, so the money figure in the memo is an illustration based on average GMV per activated user. GMV is not revenue.
- January (data starts 15 Jan) and June (data ends 13 Jun) are partial months; May 2026 is the latest complete month.
