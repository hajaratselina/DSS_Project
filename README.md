# Truth Social Events Data Warehouse

Module II project for **Decision Support Systems (801AA)**, MSc in Data Science, University of Pisa

**Team:** Selina Hajarat, Diandra Chioze, Leslie Azucena Zamora Huamancha. **Group ID:** 21. **Database:** `Group_ID_21_DB`, schema `Group_ID_21`

---

## Index: where to find each assignment

Each folder has a README that opens with the question and the answer, then the method and the checks. Read [`DECISIONS.md`](DECISIONS.md) for every rule and assumption, and [`DECISION_LOG.md`](DECISION_LOG.md) for why each changed since 28 Nov.

| # | Assignment | Main file | Result |
|---|---|---|---|
| 1 | [Data preparation and cleaning](Assignment%2001/) | 12 notebooks; the README gives the order to run them | 929,591 posts (894,401 truths + 35,190 ARFF), 487,296 users, 716,643 sample events |
| 2 | [Post categories](Assignment%2002/) | `Assignment2_post_categories.ipynb` (then parts 2-4) | 14 categories, one per post; human check of 50 labels by all three of us: 66% fit, 84% fit or arguable |
| 3 | [Warehouse schema](Assignment%2003/) | `Assignment3_DataWarehouse_v6.sql` (the README has the diagram) | schema v6: 16 tables, 8 per copy (`_python`, `_IS`), a junk dimension for the event flags, US Eastern keys |
| 4 | [One CSV per table (Python)](Assignment%2004/) | `Assignment4_split_csv.ipynb` | 8 CSVs (`dw_csv`), all checks passed |
| 5 | [Load the `_python` tables](Assignment%2005/) | `Assignment5_upload_python.ipynb` | 2,135,283 rows in 5.0 min with `pyodbc`, restartable; the tables equal the files |
| 6 | [Download 5% of the events](Assignment%2006/) | `Assignment6_download_events.ipynb` | 1,972,879 events (exactly 5.000%, `event_id % 20 = 0`); shares within 0.019 points of the full table |
| 7 | [Load the `_IS` tables (SSIS)](Assignment%2007/) | `Assignment7_SSIS/Assignment7_SSIS.slnx` | all 39,457,587 server events in 20 restartable chunks, checked against the server; 729,844 placeholder dates set to unknown |
| 8 | [Night-day score per user](Assignment%2008/) | `Assignment8_SSIS/Assignment8_SSIS.slnx` -> `results/night_day_IS.csv` | 249,421 users; posts night/day 0.564, likes 0.965 |
| 9 | [Cumulative likes per category and month](Assignment%2009/) | `Assignment9_SSIS/Assignment9_SSIS.slnx` -> `results/cumulative_likes_IS.csv` | 462 rows (14 categories × 33 months), equal to the SQL check |
| 10 | [Category average likes against the others](Assignment%2010/) | `Assignment10_SSIS/Assignment10_SSIS.slnx` -> `results/category_average_IS.csv` | Election 2.13 ... Reactions 0.35; No text 9.26, 0.93 without the copied counters |
| 11 | [Trending and flopping per user and category](Assignment%2011/) | `Assignment11_SSIS/Assignment11_SSIS.slnx` -> `results/trending_IS.csv`, `trending_trump_IS.csv` | 6.5% of posts trending, 1.0% flopping; reposts of Trump: 45 trending (44 quotes), 260 flopping |
| 12 | [Accounts with a million followers](Assignment%2012/) | `Assignment12_SSIS/Assignment12_SSIS.slnx` -> `results/big_accounts_IS.csv`, `top_likers_IS.csv` | 12 accounts; the same 10 heavy likers give 36-44% of each account's likes, almost all through repeats |
| 13 | [Is engagement concentrated in a few posts?](Assignment%2013/) | `Assignment13_SSIS/Assignment13_SSIS.slnx` -> `results/concentration_IS.csv` | the top 1% of the posts hold 58.6% of the engagement, the top 5% 86.4%; 41.6% have none |
| 14 | [Datacube (SSAS)](Assignment%2014/) | `Assignment14_SSAS/Group_ID_21_Cube.slnx`; checks `Assignment14_check.mdx` and `.sql` | cube `TruthSocial`: 6 dimensions, hierarchies Calendar, Seasons, Day part; all ten checks equal in MDX and SQL |
| 15 | [Events per account and month (MDX)](Assignment%2015/) | `Assignment15_query.mdx`; check `Assignment15_check.sql` | 33 months, 844,285 account-month rows plus each month's total; busiest September 2022 (8,480,226 events); also without repeats; equal to SQL |
| 16 | [Average yearly media storage (MDX)](Assignment%2016/) | `Assignment16_query.mdx`; check `Assignment16_check.sql` | 2022 only (the one year with media data): 72.21 GB counting every use, 51.82 GB each file once; equal to SQL |
| 17 | [Events per category against the previous year (MDX)](Assignment%2017/) | `Assignment17_query.mdx`; check `Assignment17_check.sql` | 42 rows; every category -95 to -99.9% in 2023, +804 to +2,269% in 2024 (coverage, not activity); equal to SQL |
| 18 | [Seasons above the previous year's average (MDX)](Assignment%2018/) | `Assignment18_query.mdx`; check `Assignment18_check.sql` | 46 season-category pairs, from Winter 2023 (3) to Summer 2024 (all 14); equal to SQL |
| 19 | [Which topics get more engagement than their share of the posts (MDX)](Assignment%2019/) | `Assignment19_query.mdx`; check `Assignment19_check.sql` | engagement index per year and category (share of engagement / share of posts), Leslie's question; politics led in 2022 (Election 2.20, Campaign 2.03), Community and greetings in 2024 (1.69), Campaign 0.97 with 32% of the posts; equal to SQL |
| 20 | [Reaction to the shooting of 13 July 2024 (Power BI)](Assignment%2020/) | `Assignment20_dashboard.pbix` (and `.pdf`); check `Assignment20_check.sql` | engagement in 13-19 July 66% above the week before; 8,477 at 19:00, the first full hour after the shooting, 4.2 times the usual; Campaign 16.6% -> 27.5% of the engagement, Biden 18.1% -> 8.2%; equal to SQL |
| 21 | [Donald Trump on Truth Social, 2022 (Power BI)](Assignment%2021/) | `Assignment21_dashboard.pbix` (and `.pdf`); check `Assignment21_check.sql` | 1,237 posts (0.16% of 2022's) with 17% of the engagement, 3,300 likes per post against 30 (about 110 times, 92 without repeats); peak in August 2022, when Justice and FBI became 18% of his posts; equal to SQL |

**Final check:** we ran every check script of Assignments 3 and 7-18 (SQL and MDX) again on the final database and cube. Every result matched the one in its README. Each README ends with a *Final check* section ([`DECISION_LOG.md`](DECISION_LOG.md) L-23). Assignments 19-21 were run and checked against their SQL scripts on 14 and 16 Dec (L-25 to L-27), and the revised dashboards again on 22 Dec (L-29).

Every SSIS assignment (8-13) also runs on the small `_python` tables, for checking by hand (Assignments 9-13 against a Python computation of the same result), and has a plain-SQL check script (`AssignmentN_check.sql`) whose numbers match the package's.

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

**The data folders aren't in this repository** (they're git-ignored): the course files (`ProjectData`), the outside sources used for comparisons (`truth_social`, `trump-truth-social-archive-main`, `TruthSocial_2024ElectionInitiative-main`) and the large outputs (`dw_csv`, Assignment 4; `json_download`, Assignment 6). **Shared drive of the team: [DSS group 21 - data](https://drive.google.com/drive/folders/1mXBPjIjr1SQ0orQcebYCW5Oom-sT_P4f?usp=sharing)** (access for the team only). It holds `ProjectData`, the three outside sources, the full `cleaned` folder (the CSVs, without the zips) and `dw_csv`, about 2.7 GB; `json_download` isn't on it, since the Assignment 6 notebook rebuilds it. Put the folders next to the assignment folders: every notebook reads them through `PROJECT = Path("..")`. The `cleaned` folder in the repository holds the small cleaned files and zips of the larger ones (see `cleaned/README.md`). Everything can also be rebuilt by running the notebooks.

**In the zip for Part 1** (`LDS_project_Group_ID_21.zip`): the code, READMEs, check scripts and results of Assignments 1-14, without any data. The project asks not to include the original dataset, and the derived data are rebuilt from it, so of `cleaned/` the zip keeps only its README, `categories.csv` (the 14 category definitions) and the hand-check files of Assignment 2. To rebuild the rest: the Assignment 1 notebooks, then Assignment 2, on the course files (the order is in each README). Assignment 4 then writes `dw_csv`.

**In the zip for Part 2** (`LDS_project_Group_ID_21.zip`): Assignments 15-21 (MDX queries, dashboards, check scripts and READMEs), the report (`LDS_report_Group_ID_21.pdf`, also in `report/` with its LaTeX source and figures), this README, `DECISIONS.md`, `DECISION_LOG.md` and `CHANGES_after_Part1.md`. Nothing in Assignments 1-14 changed after the first deadline.

## Repository structure

```
.
├── README.md              this file
├── DECISIONS.md           every decision and assumption, with its reason
├── DECISION_LOG.md        dated log of the changes since 28 Nov (schema v6), with the course source of each
├── Assignment 01/         data preparation and cleaning (12 notebooks + README)
├── Assignment 02/         post categories (4 notebooks + README; the hand-check files are in cleaned/)
├── Assignment 03/         warehouse schema (SQL scripts + README with the schema diagram)
├── Assignment 04/         split into one CSV per warehouse table (notebook + script + README)
├── Assignment 05/         load of the _python tables with pyodbc (notebook + README)
├── Assignment 06/         download of 5% of the server events to JSON (notebook + README)
├── Assignment 07/         SSIS load of the _IS tables (SSIS project, SQL checks, build guides, README)
├── Assignment 08/         night-day score per user (SSIS project, results CSVs, SQL checks, README)
├── Assignment 09/         cumulative likes per post, per category and month (SSIS project, results, SQL check, README)
├── Assignment 10/         average likes per post of each category against all the others (SSIS project, results, SQL check, README)
├── Assignment 11/         trending and flopping posts per user and category, and for the reposts of Trump (SSIS project, results, SQL check, README)
├── Assignment 12/         the accounts with a million followers: reach and audience concentration (SSIS project, results, SQL check, README)
├── Assignment 13/         how concentrated engagement is over the posts (SSIS project, results, SQL check, README)
├── Assignment 14/         the datacube (the SSAS project Assignment14_SSAS, SQL and MDX checks, README)
├── Assignment 15-19/     MDX queries on the cube (query, SQL check, README each)
├── Assignment 20/         Power BI dashboard on the reaction to 13 July 2024 (report, PDF, SQL check, README)
├── Assignment 21/         Power BI dashboard on Donald Trump's posts in 2022 (report, PDF, SQL check, README)
├── cleaned/               cleaned files (small ones as CSV, large ones zipped) + README
├── report/                the report: LaTeX source (Overleaf) and its figures
└── CHANGES_after_Part1.md     changes to the Part 1 code after Part 1 is handed in
```

Each assignment has its own folder with its own README.

## Key decisions (summary)

The full list, with reasons, is in [`DECISIONS.md`](DECISIONS.md). In short:

- **Facts:** one row per event (creation, like, retruth, reply); likes are the `LI` events. Date and hour keys in US Eastern time, the platform's home zone (stored times stay UTC).
- **Flag, don't delete:** repeated events, placeholder dates (they point to the unknown date), the eight posts that copy Trump's first post and every retruth with copied counters are kept and flagged. User ids that share a username are linked, not merged. The retruths with copied counters (5,756 posts of 2022 with 26.6% of the likes with a known date, 26.2% of all likes) get a second result in Assignments 9-11 (L-13).
- **The events sample is not a small copy of the full table:** it contains events of the ARFF posts, which the server table lacks (server: 2022-2024 only). From Assignment 7 on, only the server's events are used.
- **Surrogate keys** are generated in Python (Assignment 4). Every dimension has an unknown member with key -1.
- **Seasons** are meteorological (winter Dec-Feb, with December counted in the following winter). **Night** is 20:00-07:59.
- **Categories:** 14, one per post, from Assignment 2.

## Tools

- **Python, cleaning code (Assignment 1):** the standard library only, so it can be reused in Assignments 4-6 (where pandas-like packages aren't allowed).
- **Python, Assignments 4-6:** the standard library, plus `pyodbc` (the database driver, ODBC Driver 18) for Assignments 5 and 6. The database password is never stored in the repository.
- **Python, post categories (Assignment 2):** pandas, scikit-learn and mlxtend (any package is allowed there, and the code isn't reused later).
- **Jupyter notebooks** for every Python assignment (1, 2, 4, 5, 6).
- **SQL Server (SSMS)** for the warehouse and the read-only check scripts; **SSIS** for the load (Assignment 7) and the queries (Assignments 8-13); **SSAS** for the cube (Assignment 14, Part 1); **MDX** for Assignments 15-19; **Power BI Desktop**, with a live connection to the cube, for the dashboards (Assignments 20-21). The report is written in LaTeX (Overleaf).
- **SSIS projects and the password:** the repository holds none. The committed projects and packages are *DontSaveSensitive*. To run one, set the project **and its packages** to *EncryptSensitiveWithUserKey* and save the password in `DW.conmgr`; before committing, set them all back to *DontSaveSensitive* (Assignment 7-13 READMEs).
- **SSAS project and the password (Assignment 14):** Visual Studio needs the *Analysis Services Projects* extension. `DW.ds` is committed without the password (`PasswordRemoved`). Type it in `DW.ds` only to deploy. Visual Studio then rewrites `DW.ds` and the `.dwproj` (no password, but a changed connection string): undo both with `git restore` before committing (Assignment 14 README).
- **SSIS output files (Assignments 8-13):** each package writes to `@[$Project::OutputFolder]`, a parameter in `Project.params` that each of us sets to the `results` folder of our own copy. Visual Studio also saves the last value of that expression (the default, `C:\Users\hajar\GitHub\LDS-repo\...`) inside each file connection; that saved value is never used, because the expression is evaluated again at every run.
