# Truth Social Events Data Warehouse

Module II project for **Decision Support Systems (801AA)** · MSc in Data Science · University of Pisa

**Team:** Selina Hajarat, Diandra Chioze, Leslie Azucena Zamora Huamancha · **Group ID:** 21 · **Database:** `Group_ID_21_DB`, schema `Group_ID_21`

---

## About the project

We build a data warehouse on posts, users and events (likes, retruths, replies and post creations) from Truth Social. The project covers the whole pipeline:

1. Clean and integrate the source data.
2. Define categories for the posts.
3. Design a warehouse schema.
4. Load it with Python and with SSIS.
5. Answer analytical questions with queries.
6. Build a datacube, and query and visualize it with MDX and dashboards.

## Data

| Source | What it contributes |
|---|---|
| Truth Social dataset, 2022 release ([Gerard et al. 2023](https://arxiv.org/pdf/2303.11240), [Zenodo](https://zenodo.org/records/7531625)) | Posts, users, follow graph, link tables (hashtags, URLs, media), quotes |
| 2024 election collection ([Shah et al. 2024](https://arxiv.org/html/2411.01330v1), [repo](https://github.com/kashish-s/TruthSocial_2024ElectionInitiative)) | Posts of 2024 (part of `truths.csv`) |
| Trump Truth Social archive ([stiles](https://github.com/stiles/trump-truth-social-archive)) | Extra posts in `additional_truths.arff` |
| `subsample_events.xml` | A sample of events (provided with the course) |
| `ProjectAdditionalData2627.dbo.events` (course server) | The full events table: 39,457,587 events, read-only |

**The data folders are not in this repository** (they are git-ignored): the course files (`ProjectData`), the outside sources used for comparisons (`truth_social`, `trump-truth-social-archive-main`, `TruthSocial_2024ElectionInitiative-main`) and the large outputs (`dw_csv`, Assignment 4; `json_download`, Assignment 6). **Shared drive of the team: [DSS group 21 – data](https://drive.google.com/drive/folders/1mXBPjIjr1SQ0orQcebYCW5Oom-sT_P4f?usp=sharing)** (access for the team only). It holds `ProjectData`, the three outside sources, the full `cleaned` folder (the CSVs, without the zips) and `dw_csv`, about 2.7 GB; `json_download` is not on it, since the Assignment 6 notebook rebuilds it. Put the folders next to the assignment folders: every notebook reads them through `PROJECT = Path("..")`. The `cleaned` folder in the repository holds the small cleaned files and zips of the larger ones (see `cleaned/README.md`); everything can also be rebuilt by running the notebooks.

## Repository structure

```
.
├── README.md              this file
├── DECISIONS.md           every decision and assumption, with its reason
├── DECISION_LOG.md        dated log of the changes since 28 Nov (schema v6), with the course source of each
├── Assignment 1/          data preparation and cleaning (12 notebooks + README)
├── Assignment 2/          post categories (4 notebooks + README + hand-check files)
├── Assignment 3/          warehouse schema (SQL scripts + README with the schema diagram)
├── Assignment 4/          split into one CSV per warehouse table (notebook + script + README)
├── Assignment 5/          load of the _python tables with pyodbc (notebook + README)
├── Assignment 6/          download of 5% of the server events to JSON (notebook + README)
├── Assignment 7/          SSIS load of the _IS tables (SSIS project, SQL checks, build guides, README)
├── Assignment 8/          night-day score per user (SSIS project, results CSVs, SQL checks, README)
├── Assignment 9/          cumulative likes per post, per category and month (SSIS project, results, SQL check, README)
├── Assignment 10/         average likes per post of each category against all the others (SSIS project, results, SQL check, README)
├── Assignment 11/         trending and flopping posts per user and category, and for the reposts of Trump (SSIS project, results, SQL check, README)
├── Assignment 12/         the accounts with a million followers: reach and audience concentration (SSIS project, results, SQL check, README)
├── Assignment 13/         how concentrated engagement is over the posts (SSIS project, results, SQL check, README)
├── Assignment 14/         the datacube (the SSAS project Assignment14_SSAS, SQL and MDX checks, README)
└── cleaned/               cleaned files (small ones as CSV, large ones zipped) + README
```

Each assignment has its own folder with its own README.

## Progress

| # | Assignment | Status |
|---|---|---|
| 1 | Data preparation and cleaning | Done: 929,591 posts (894,401 truths + 35,190 ARFF), 487,296 users, 716,643 events in the sample |
| 2 | Post profiling (categories) | Done: 14 categories, one per post; human check of 50 labels by two blind readers: 66% fit, 84% fit or arguable |
| 3 | Warehouse schema (`python` and `IS` copies) | Done: schema v6, 16 tables in `Group_ID_21_DB` (8 per copy: no bridges, a junk dimension for the event flags; US Eastern date and hour keys); server events table checked |
| 4 | Python: split the data into one CSV per table | Done (v6, 30 Nov): 8 CSVs, all checks passed (keys, read-back, uniqueness, flag formula, Eastern creation keys) |
| 5 | Python: populate the `python` tables | Done (v6; reloaded 1 Dec): 2,135,283 rows in 5.0 min with `pyodbc`, restartable after a dropped connection (needed once on 30 Nov); database = files |
| 6 | Python: download at least 5% of the events to JSON | Done: 1,972,879 events (5.000%, `event_id % 20 = 0`), 210 MB; a systematic 1-in-20 sample whose event-type shares match the full table within 0.019 points |
| 7 | SSIS: load the `IS` tables, with the event preprocessing from Assignment 1 | Done (v6; reloaded 2 Dec, identical checks): dimensions identical to the `python` copy; all 39,457,587 server events loaded in 20 restartable chunks and checked against the server; 729,844 placeholder dates set to the unknown date |
| 8 | Night–day score per user | Done (2 Dec): SSIS project `Assignment8_SSIS` (first built by Diandra, 1 Dec; rerun identical); 249,421 users; posts night/day 0.564, likes 0.965; checked with plain SQL and 10 users by hand |
| 9 | Cumulative likes per category and month | Done (3 Dec): 462 rows (14 categories × 33 months), equal to the SQL check; running total with Merge Join |
| 10 | Category average likes against the others | Done (3 Dec): 14 rows, equal to the SQL check; Election 2.13 … Reactions 0.35 (No text 9.26, 0.93 without the copied counters); others pooled with an Aggregate and a Merge Join |
| 11 | Trending and flopping per user and category | Done (4 Dec): Diandra's version of 3 Dec checked and rebuilt on the same design (L-15); 4 files equal to the SQL check; 6.5% of posts trending, 1.0% flopping; Trump file with quotes: 45 trending (44 quotes), 260 flopping (all retruths) |
| 12 | Accounts with a million followers: reach and who likes them | Done (5 Dec): 12 accounts, both files equal to the SQL check (L-17); people 0.63–1.07 likes per post per 1,000 followers, media brands 0.15–0.34; the same 10 heavy likers give 36–44% of every account's likes, almost all through repeats |
| 13 | Is engagement concentrated in a few posts? | Done (5 Dec): Leslie's question, rebuilt on the server's events (L-19); 120 rows, both files equal their checks. The top 1% of the 890,277 posts hold 58.6% of the engagement, the top 5% 86.4%; 41.6% of posts have none (mostly 2022 retruths). Without copied counters 51.2 / 83.3%, without repeats 44.4 / 78.3%, 2024 scrape 31.7 / 54.9% |
| 14 | Datacube | Done (7 Dec): Diandra's cube (6 Dec), reviewed and redeployed (L-20): cube `TruthSocial` on the `_IS` tables (L-20): 6 dimensions (User twice, as Actor and Author), hierarchies Calendar, Seasons and Day part, measures Events, Posts, Media KB (each use and first use) and calculated Likes, Retruths, Replies, Engagement, Likes per Post, Media GB; all ten checks (C1–C10) equal in the cube and in SQL |
| 15–21 | MDX queries and dashboards | Not started |

## Deadlines

| Date | What |
|---|---|
| 24 Nov 2026 | Mandatory project check: done; the instructors confirmed that the points in `DECISIONS.md` are ours to decide and advised simplifying the schema (v5) |
| 11 Dec 2026 | Part 1 (Assignments 1–14); the group database is locked after this date |
| 18 Dec 2026 | Part 2 (MDX, dashboards, report of at most 10 pages) |

## Key decisions (summary)

The full list, with reasons, is in [`DECISIONS.md`](DECISIONS.md). In short:

- **Facts:** one row per event (creation, like, retruth, reply); likes are the `LI` events; date and hour keys in US Eastern time, the platform's home zone (stored times stay UTC).
- **Flag, don't delete:** repeated events, placeholder dates (they point to the unknown date), the eight posts that copy Trump's first post and every retruth with copied counters are kept and flagged; user ids that share a username are linked, not merged. The retruths with copied counters (5,756 posts of 2022 with 26.6% of the likes with a known date, 26.2% of all likes) get a second result in Assignments 9–11 (L-13).
- **The events sample is not a small copy of the full table:** it contains events of the ARFF posts, which the server table lacks (server: 2022–2024 only). From Assignment 7 on, only the server's events are used.
- **Surrogate keys** are generated in Python (Assignment 4); every dimension has an unknown member with key −1.
- **Seasons** are meteorological (winter Dec–Feb, with December counted in the following winter); **night** is 20:00–07:59.
- **Categories:** 14, one per post, from Assignment 2.

## Tools

- **Python, cleaning code (Assignment 1):** the standard library only, so it can be reused in Assignments 4–6 (where pandas-like packages are not allowed).
- **Python, Assignments 4–6:** the standard library, plus `pyodbc` (the database driver, ODBC Driver 18) for Assignments 5 and 6. The database password is never stored in the repository.
- **Python, post categories (Assignment 2):** pandas, scikit-learn and mlxtend (any package is allowed there, and the code is not reused later).
- **Jupyter notebooks** for every Python assignment (1, 2, 4, 5, 6).
- **SQL Server (SSMS)** for the warehouse and the read-only check scripts; **SSIS** for the load (Assignment 7) and the queries (Assignments 8–13); **SSAS** for the cube (Assignment 14, Part 1); **MDX** and the dashboards in Part 2.
- **SSIS projects and the password:** the repository holds none; the committed projects and packages are *DontSaveSensitive*. To run one, set the project **and its packages** to *EncryptSensitiveWithUserKey* and save the password in `DW.conmgr`; before committing, set them all back to *DontSaveSensitive* (Assignment 7–13 READMEs).
- **SSAS project and the password (Assignment 14):** Visual Studio needs the *Analysis Services Projects* extension. `DW.ds` is committed without the password (`PasswordRemoved`); type it in `DW.ds` only to deploy. Visual Studio then rewrites `DW.ds` and the `.dwproj` (no password, but a changed connection string): undo both with `git restore` before committing (Assignment 14 README).
- **SSIS output files (Assignments 8–13):** each package writes to `@[$Project::OutputFolder]`, a parameter in `Project.params` that each of us sets to the `results` folder of our own copy. Visual Studio also saves the last value of that expression (the default, `C:\Users\hajar\GitHub\LDS-repo\…`) inside each file connection; that saved value is never used, because the expression is evaluated again at every run.

## Where to start

- [`Assignment 1/`](Assignment%201/): the notebooks, the order to run the cleaning notebooks, and the cleaning rules.
- [`Assignment 2/`](Assignment%202/): run it after Assignment 1. The four notebooks, the 14 categories and the files the warehouse takes over (`categories.csv`, `post_categories.csv`).
- [`Assignment 3/`](Assignment%203/): the schema diagram, the table script and the server checks.
- [`Assignment 4/`](Assignment%204/): the warehouse CSVs (run after Assignments 1 and 2; writes `dw_csv`).
- [`Assignment 5/`](Assignment%205/): the load of the `_python` tables from `dw_csv`.
- [`Assignment 6/`](Assignment%206/): the 5% download (standalone).
- [`Assignment 7/`](Assignment%207/): the SSIS project (open `Assignment7_SSIS/Assignment7_SSIS.slnx` in Visual Studio with the SSIS extension).
- [`Assignment 8/`](Assignment%208/): the night-day score (`Assignment8_SSIS/Assignment8_SSIS.slnx`; results in `results/`).
- [`Assignment 9/`](Assignment%209/): the cumulative likes per post (`Assignment9_SSIS/Assignment9_SSIS.slnx`; results in `results/`).
- [`Assignment 10/`](Assignment%2010/): each category's average likes per post against all the others (`Assignment10_SSIS/Assignment10_SSIS.slnx`; results in `results/`).
- [`Assignment 11/`](Assignment%2011/): trending and flopping posts per user and category (`Assignment11_SSIS/Assignment11_SSIS.slnx`; results in `results/`).
- [`Assignment 12/`](Assignment%2012/): the accounts with a million followers (`Assignment12_SSIS/Assignment12_SSIS.slnx`; results in `results/`).
- [`Assignment 13/`](Assignment%2013/): how concentrated engagement is over the posts (`Assignment13_SSIS/Assignment13_SSIS.slnx`; results in `results/`).
- [`Assignment 14/`](Assignment%2014/): the datacube (open `Assignment14_SSAS/Group_ID_21_Cube.slnx` in Visual Studio, set the password in `DW.ds`, deploy; the README has the steps).
- [`DECISIONS.md`](DECISIONS.md): read this before writing any query; [`DECISION_LOG.md`](DECISION_LOG.md) explains each change since 28 Nov and where in the course it comes from.
