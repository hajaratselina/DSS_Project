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

**The course data files are not in this repository.** They come from the course material. The `cleaned` folder holds the small cleaned files and zips of the larger ones (see `cleaned/README.md`); the rest is rebuilt by running the notebooks. Each notebook has a path at the top that you set to the folder where you keep the data.

## Repository structure

```
.
├── README.md              this file
├── DECISIONS.md           every decision and assumption, with its reason
├── Assignment 1/          data preparation and cleaning (12 notebooks + README)
├── Assignment 2/          post categories (4 notebooks + README + hand-check files)
├── Assignment 3/          warehouse schema (SQL scripts + README with the schema diagram)
├── Assignment 4/          split into one CSV per warehouse table (notebook + script + README)
├── Assignment 5/          load of the _python tables with pyodbc (notebook + README)
└── cleaned/               cleaned files (small ones as CSV, large ones zipped) + README
```

Each assignment has its own folder with its own README.

## Progress

| # | Assignment | Status |
|---|---|---|
| 1 | Data preparation and cleaning | Done |
| 2 | Post profiling (categories) | Done: 14 categories, one per post (the human check of 50 labels is open) |
| 3 | Warehouse schema (`python` and `IS` copies) | Done: 22 tables in `Group_ID_21_DB`; server events table checked |
| 4 | Python: split the data into one CSV per table | Next |
| 5 | Python: populate the `python` tables | Not started |
| 6 | Python: download at least 5% of the events to JSON | Not started |
| 7 | SSIS: load the `IS` tables, with the event preprocessing from Assignment 1 | Not started |
| 8 | Night–day score per user | Not started |
| 9–10 | Likes per category | Not started |
| 11 | Trending and flopping per user and category | Not started |
| 12–13 | Free queries in SSIS | Not started |
| 14 | Datacube | Not started |
| 15–21 | MDX queries and dashboards | Not started |

## Deadlines

| Date | What |
|---|---|
| 27 Nov 2026 | Mandatory project check (bring `DECISIONS.md`) |
| 11 Dec 2026 | Part 1 (Assignments 1–14); the group database is locked after this date |
| 18 Dec 2026 | Part 2 (MDX, dashboards, report of at most 10 pages) |

## Key decisions (summary)

The full list, with reasons, is in [`DECISIONS.md`](DECISIONS.md). In short:

- **Facts:** one row per event (creation, like, retruth, reply); likes are the `LI` events; all times in UTC.
- **Flag, don't delete:** repeated events, placeholder dates and times, and the eight posts that copy Trump's first post are kept and flagged.
- **The events sample is not a small copy of the full table:** it contains events of the ARFF posts, which the server table lacks. Hand checks compare truths posts only.
- **Seasons** are meteorological (winter Dec–Feb, with December counted in the following winter); **night** is 20:00–07:59.
- **Categories:** 14, one per post, from Assignment 2.

## Tools

- **Python, cleaning code (Assignment 1):** the standard library only, so it can be reused in Assignments 4–6 (where pandas-like packages are not allowed).
- **Python, post categories (Assignment 2):** pandas, scikit-learn and mlxtend (any package is allowed there, and the code is not reused later).
- **Jupyter notebooks** for profiling, cleaning and the categories.
- **SQL Server (SSMS)** for the warehouse; **SSIS** for the load; **SSAS and MDX** for the cube in Part 2.

## Where to start

- [`Assignment 1/`](Assignment%201/): the notebooks, the order to run the cleaning notebooks, and the cleaning rules.
- [`Assignment 2/`](Assignment%202/): run it after Assignment 1. The four notebooks, the 14 categories and the files the warehouse takes over (`categories.csv`, `post_categories.csv`).
- [`Assignment 3/`](Assignment%203/): the schema diagram, the table script and the server checks.
- [`DECISIONS.md`](DECISIONS.md): read this before writing any query.
