# Truth Social Events Data Warehouse

Module II project for **Decision Support Systems (801AA)** · MSc in Data Science · University of Pisa

**Team:** _name 1_, _name 2_, _name 3_ · **Group ID:** _to fill in_

---

## About the project

We build a data warehouse on posts, users and events (likes, retruths, replies and similar) from Truth Social. The project covers the whole pipeline:

1. Clean and integrate the source data.
2. Design a warehouse schema.
3. Load it with Python and with SSIS.
4. Answer analytical questions with queries.
5. Build a datacube, and query and visualize it with MDX and dashboards.

## Data

| Source | What it contributes |
|---|---|
| Truth Social dataset, 2022 release ([Gerard et al. 2023](https://arxiv.org/pdf/2303.11240), [Zenodo](https://zenodo.org/records/7531625)) | Posts, users, follow graph, link tables (hashtags, URLs, media), quotes |
| 2024 election collection ([Shah et al. 2024](https://arxiv.org/html/2411.01330v1), [repo](https://github.com/kashish-s/TruthSocial_2024ElectionInitiative)) | Posts of 2024 (part of `truths.csv`) |
| Trump Truth Social archive ([stiles](https://github.com/stiles/trump-truth-social-archive)) | Extra posts in `additional_truths.arff` |
| `subsample_events.xml` | Events (provided with the course) |

**The data files are not in this repository.** They come from the course material. Each notebook has a `DATA` path at the top that you set to the folder where you keep them.

## Repository structure

```
.
├── README.md              this file
└── Assignment 1/          data preparation and cleaning (12 notebooks + README)
```

Each assignment gets its own folder with its own README. More folders are added as the work progresses.

## Progress

| # | Assignment | Status |
|---|---|---|
| 1 | Data preparation and cleaning | Done (small items open, see the folder README) |
| 2 | Post profiling (categories) | Not started |
| 3 | Warehouse schema (`python` and `IS` copies) | Not started |
| 4 | Python: split the data into one CSV per table | Not started |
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
| 27 Nov 2026 | Mandatory project check |
| 11 Dec 2026 | Part 1 (Assignments 1–14); the group database is locked after this date |
| 18 Dec 2026 | Part 2 (MDX, dashboards, report of at most 10 pages) |

## Tools

- **Python:** the standard library only in the cleaning code, so it can be reused in Assignments 4–6 (where pandas-like packages are not allowed).
- **Jupyter notebooks** for profiling and cleaning.
- **SQL Server and SSIS** for the warehouse and its load; **MDX** for the cube queries in Part 2.

## Where to start

Open [`Assignment 1/`](Assignment%201/) and read its README: it lists every notebook, the order to run the cleaning notebooks, the assumptions we made and the questions that are still open.
