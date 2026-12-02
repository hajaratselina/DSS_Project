/* =====================================================================
   Assignment7_assumption_checks.sql   (group 21, schema v6, _IS tables)
   ---------------------------------------------------------------------
   Read-only checks to run BEFORE we finalise DECISIONS.md and the
   Assumptions section of the report. Nothing is written or changed.
   Each check says which assumption it tests and what result keeps it.
   Run in SSMS on Group_ID_21_DB; one result grid per check.
   Swap _IS for _python to run the same checks on the Python copy.
   v6: dates and hours are US Eastern (L-07); placeholder dates are the
   unknown date -1 (L-01), so the date-based checks (C1, C8-C10)
   show them apart. First run on v5: 28 Nov 2026.
   ===================================================================== */
USE Group_ID_21_DB;
GO

/* ---------------------------------------------------------------------
   C1  Events per month, US Eastern  (D1, Q17-Q18: year-over-year comparisons)
   Keeps the assumption if: the gaps we expect show up (2023 almost
   empty), so year-over-year results must name the months covered.
   Events with an unknown date (-1) are left out here; C8 counts them.
   --------------------------------------------------------------------- */
SELECT d.year, d.month,
       COUNT_BIG(*)                                   AS events,
       SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END) AS posts_created
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_DATE_IS   d ON d.date_key = f.date_key
WHERE  f.date_usable = 1
GROUP  BY d.year, d.month
ORDER  BY d.year, d.month;

/* ---------------------------------------------------------------------
   C2  Events vs the post's counters  (D4b: events generated from counters)
   Keeps the assumption if: almost every post matches for LI, and RET/REP
   match for most posts (repeats are part of the generated counts).
   --------------------------------------------------------------------- */
WITH per_post AS (
    SELECT f.post_key,
           SUM(CASE WHEN t.event_type_code = 'LI'  THEN 1 ELSE 0 END) AS li_events,
           SUM(CASE WHEN t.event_type_code = 'RET' THEN 1 ELSE 0 END) AS ret_events,
           SUM(CASE WHEN t.event_type_code = 'REP' THEN 1 ELSE 0 END) AS rep_events
    FROM   Group_ID_21.FACT_EVENTS_IS    f
    JOIN   Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
    GROUP  BY f.post_key
)
SELECT COUNT(*)                                                   AS posts_with_events,
       SUM(CASE WHEN p.like_count    = pp.li_events  THEN 1 ELSE 0 END) AS li_match,
       SUM(CASE WHEN p.retruth_count = pp.ret_events THEN 1 ELSE 0 END) AS ret_match,
       SUM(CASE WHEN p.reply_count   = pp.rep_events THEN 1 ELSE 0 END) AS rep_match,
       SUM(CASE WHEN p.like_count IS NULL THEN 1 ELSE 0 END)            AS no_counters
FROM   per_post pp
JOIN   Group_ID_21.DIM_POST_IS p ON p.post_key = pp.post_key;

/* ---------------------------------------------------------------------
   C3  Events on posts with no counted creation  (L2, W8, A16)
   Keeps the assumption if: the count stays small (we found 4,124 post ids
   without a creation event and 302 posts with media among them).
   --------------------------------------------------------------------- */
WITH created AS (
    SELECT DISTINCT post_key FROM Group_ID_21.FACT_EVENTS_IS WHERE post_created = 1
)
SELECT COUNT(DISTINCT f.post_key) AS posts_without_creation,
       COUNT_BIG(*)               AS events_on_them,
       SUM(CASE WHEN p.media_count > 0 THEN 1 ELSE 0 END) AS events_on_posts_with_media
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_POST_IS    p ON p.post_key = f.post_key
WHERE  f.post_key NOT IN (SELECT post_key FROM created)
  AND  f.post_key <> -1;

/* ---------------------------------------------------------------------
   C4  Linked accounts  (W5, L-10: every id kept, linked by same_account_as)
   Keeps the assumption if: their events are a negligible share, so
   counting them as separate users does not move any top-k result.
   v6: 126 linked ids (78 usernames under 204 ids), the four twin pairs among them.
   --------------------------------------------------------------------- */
SELECT u.username, u.user_id, u.same_account_as,
       COUNT_BIG(f.event_key) AS events_as_actor
FROM   Group_ID_21.DIM_USER_IS   u
LEFT JOIN Group_ID_21.FACT_EVENTS_IS f ON f.actor_user_key = u.user_key
WHERE  u.same_account_as IS NOT NULL
GROUP  BY u.username, u.user_id, u.same_account_as
ORDER  BY u.username;

/* ---------------------------------------------------------------------
   C5  Who makes the repeats  (D4b: repeats counted, only flagged)
   Keeps the assumption if: repeats are spread over many users. If a few
   users hold most of them, user rankings should be shown both ways.
   --------------------------------------------------------------------- */
WITH r AS (
    SELECT actor_user_key, COUNT_BIG(*) AS repeats
    FROM   Group_ID_21.FACT_EVENTS_IS
    WHERE  is_repeat = 1 AND actor_user_key <> -1
    GROUP  BY actor_user_key
)
SELECT TOP 20 u.username, r.repeats,
       CAST(100.0 * r.repeats / SUM(r.repeats) OVER () AS DECIMAL(6,2)) AS pct_of_all_repeats
FROM   r
JOIN   Group_ID_21.DIM_USER_IS u ON u.user_key = r.actor_user_key
ORDER  BY r.repeats DESC;

/* ---------------------------------------------------------------------
   C6  Dominant posts by event type  (D4a: kept and flagged)
   Tells us how much Assignments 10-11 move when the flag is used.
   --------------------------------------------------------------------- */
SELECT t.event_type_code,
       COUNT_BIG(*)                                             AS events,
       SUM(CASE WHEN f.dominant_post = 1 THEN 1 ELSE 0 END)    AS on_dominant_posts,
       CAST(100.0 * SUM(CASE WHEN f.dominant_post = 1 THEN 1 ELSE 0 END)
            / COUNT_BIG(*) AS DECIMAL(6,3))                     AS pct_dominant
FROM   Group_ID_21.FACT_EVENTS_IS    f
JOIN   Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
GROUP  BY t.event_type_code
ORDER  BY t.event_type_code;

/* ---------------------------------------------------------------------
   C7  Category confidence  (W-category, Q12-Q15: per-category results)
   Keeps the assumption if: low-confidence categories are a minority.
   Otherwise per-category answers should also be run on high confidence.
   --------------------------------------------------------------------- */
SELECT ISNULL(p.category_source, '(none)')     AS category_source,
       ISNULL(p.category_confidence, '(none)') AS category_confidence,
       COUNT(*)                                AS posts
FROM   Group_ID_21.DIM_POST_IS p
GROUP  BY p.category_source, p.category_confidence
ORDER  BY posts DESC;

/* ---------------------------------------------------------------------
   C8  Known and unknown dates per year  (D1, L-01: placeholder = unknown date)
   Keeps the assumption if: every unknown date sits in the row year = -1
   (the unknown member), it holds only likes, retruths and replies, and
   its share is about 17% of the 2024 events (L-01). Every other row has
   date_unusable = 0 and hour_unusable = 0.
   --------------------------------------------------------------------- */
SELECT d.year,
       COUNT_BIG(*)                                               AS events,
       SUM(CASE WHEN f.date_usable = 0 THEN 1 ELSE 0 END)        AS date_unusable,
       SUM(CASE WHEN f.time_of_day_usable = 0 THEN 1 ELSE 0 END) AS hour_unusable,
       SUM(CASE WHEN f.time_from_post = 1 THEN 1 ELSE 0 END)     AS time_from_post_id,
       SUM(CASE WHEN f.post_created = 1 THEN 1 ELSE 0 END)       AS posts_created
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_DATE_IS   d ON d.date_key = f.date_key
GROUP  BY d.year
ORDER  BY d.year;

/* the unknown dates by the year of their post (for the report: which years lose dates) */
SELECT YEAR(p.created_at)  AS post_year,
       COUNT_BIG(*)        AS events_with_unknown_date
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_POST_IS   p ON p.post_key = f.post_key
WHERE  f.date_key = -1
GROUP  BY YEAR(p.created_at)
ORDER  BY post_year;

/* ---------------------------------------------------------------------
   C9  Busiest days, US Eastern  (L-04, Assignment 20)
   Replaces the UTC figures of L-04: the 15 busiest days overall and the
   10 busiest of 2024, events with a known date only.
   --------------------------------------------------------------------- */
SELECT TOP 15 d.full_date, d.day_name, COUNT_BIG(*) AS events
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_DATE_IS   d ON d.date_key = f.date_key
WHERE  f.date_key <> -1
GROUP  BY d.full_date, d.day_name
ORDER  BY events DESC;

SELECT TOP 10 d.full_date, d.day_name, COUNT_BIG(*) AS events
FROM   Group_ID_21.FACT_EVENTS_IS f
JOIN   Group_ID_21.DIM_DATE_IS   d ON d.date_key = f.date_key
WHERE  f.date_key <> -1 AND d.year = 2024
GROUP  BY d.full_date, d.day_name
ORDER  BY events DESC;

/* ---------------------------------------------------------------------
   C10 The week of Assignment 20 (13-19 July 2024), US Eastern, by type
   Keeps the choice of week if: the shooting (13 Jul) and the RNC
   (15-18 Jul) days stay the peak of the week.
   --------------------------------------------------------------------- */
SELECT d.full_date, d.day_name,
       COUNT_BIG(*)                                                  AS events,
       SUM(CASE WHEN t.event_type_code = 'CR'  THEN 1 ELSE 0 END)   AS cr,
       SUM(CASE WHEN t.event_type_code = 'LI'  THEN 1 ELSE 0 END)   AS li,
       SUM(CASE WHEN t.event_type_code = 'RET' THEN 1 ELSE 0 END)   AS ret,
       SUM(CASE WHEN t.event_type_code = 'REP' THEN 1 ELSE 0 END)   AS rep
FROM   Group_ID_21.FACT_EVENTS_IS    f
JOIN   Group_ID_21.DIM_DATE_IS       d ON d.date_key = f.date_key
JOIN   Group_ID_21.DIM_EVENT_TYPE_IS t ON t.event_type_key = f.event_type_key
WHERE  f.date_key BETWEEN 20240713 AND 20240719
GROUP  BY d.full_date, d.day_name
ORDER  BY d.full_date;
