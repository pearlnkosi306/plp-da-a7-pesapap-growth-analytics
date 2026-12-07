# Memo: Should PesaPap roll out the simplified sign-up screen?

**To:** Head of Growth  **From:** Buhle Pearl Nkosi, Data Analyst  **Date:** 7 December 2026
**Data:** 3,000 users in the onboarding experiment; 12,000 transactions, 15 Jan to 13 Jun 2026

## Result
The simplified screen (group B) converted **13.8%** of users against **10.5%** for the current screen (group A). That is a gain of **3.3 percentage points**, a **relative lift of about 32%**. The 95% confidence interval for the absolute lift is **+1.0 to +5.7 points**. A chi-square test gives **p = 0.0052**, well below α = 0.05, so we reject the hypothesis that the screens perform the same: a gap this large would arise by chance about 1 time in 200. The test had about 80% power for a lift of this size. Group mix by county, acquisition channel and signup date was balanced.

## Impact
PesaPap signs up roughly **750 users a month**. At the central estimate that is about **25 extra converted users a month**, and about **8** at the cautious end of the interval (up to about 43 at the top). If each converted user is worth the average observed so far (about KES 4,000 of transaction value, GMV), that is roughly **KES 100,000 extra GMV a month, or about KES 30,000 on the cautious estimate**. This is GMV, not revenue, and it counts only the first months of a user's life, so the lifetime gain is larger. For context, clean GMV was KES 3.37M in May 2026 (1,690 active users, +19.8% on April), activation is 90.5%, and 54% of a signup cohort is still transacting in its second month.

## Recommendation
**Roll out the simplified sign-up screen**, since the benefit is statistically clear and the change is low-risk. Before or alongside launch:
1. Confirm with engineering that assignment was truly random (see caveats).
2. Track conversion weekly for the first month and confirm the effect holds outside the test.
3. Check that converted users go on to transact, not just convert, and that complaints and drop-off later in onboarding have not risen.

## Caveats
- **Data quality:** 3,737 transactions (31% of the total, KES 5.0M) are dated before the user's signup. I excluded them from all KPIs because I cannot tell which date is wrong. The source system should be fixed. The experiment table is unaffected.
- **Group sizes:** the split is 1,443 vs 1,557 instead of about 50/50 (p = 0.037). User mix is otherwise identical across groups, so this is probably chance, but it should be verified.
- **Size of the effect:** the interval is wide (+1.0 to +5.7 points), so plan on the lower end. Results that just clear significance tend to overstate the true effect.
- **Definitions and scope:** "converted" is not defined in the data and is not linked to transactions, so the KES figure is an illustration using average GMV per activated user. Sign-ups ran January to April 2026 with no holiday or salary-period peaks, so seasonality is untested.
