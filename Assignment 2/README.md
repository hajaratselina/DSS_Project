# Assignment 2: Post Categories

**Project:** Truth Social Events Data Warehouse · Decision Support Systems (801AA), Module II · University of Pisa

**In short:** the posts need meaningful, interpretable categories. We give each post one of 14: 11 topics, plus Reactions, Other and No text, from rules, data mining and a classifier. A blind human check of 50 labels gives 66% fit and 84% fit or arguable. Two broad categories, *Other* and *Media*, hold 38% of the posts (see *The two broad categories* below).

Assignment 2 asks for a set of **meaningful, clearly defined and interpretable categories for the posts**, based on their topics and/or other information in the dataset, defined by hand or with data mining. This folder holds the four Jupyter notebooks that build them. They read the cleaned files of Assignment 1 and write the category dimension the data warehouse needs (`categories.csv`) and the category of every post (`post_categories.csv`). Every notebook is saved with its outputs, so the results can be read without re-running anything.

*Revised on 15 November 2026 after the team's review:* word lists checked against their most frequent matches; community tags no longer hide a topic named in the sentence; two categories renamed and all definitions widened to match the lists; a test-based rule for small classes; the classifier scores reported as agreement with the rules, not accuracy; the hand check weighted by group size. *22 November:* the human check of 50 posts done (section 4). *1 December:* both hand checks described as checks of plausibility, with their limits (team's review of Assignments 1–7).

---

## 1. What is in this folder

| Notebook | What it does | Reads (in `cleaned/`) | Writes (in `cleaned/`) | Needs |
|---|---|---|---|---|
| `Assignment2_post_categories.ipynb` (Part 1) | Profile: what do the posts offer to define categories with, and how far does each signal reach? | `posts_clean.csv`, `posts_arff_clean.csv`, `post_text_fields.csv`, `text_hashtags.csv`, `text_mentions.csv`, `text_urls.csv`, `text_places.csv`, `post_hashtags.csv`, `hashtag_items.csv` | nothing | pandas |
| `Assignment2_post_categories_part2_rules.ipynb` (Part 2) | Rule-based labels: hand-made lists of hashtags, domains, mentions and words, and a points system that gives **one main category per post** | the post files, `text_hashtags.csv`, `post_hashtags.csv`, `hashtag_items.csv`, `text_urls.csv`, `text_mentions.csv` | `rule_labels.csv` | pandas, numpy (about 5 minutes) |
| `Assignment2_post_categories_part3_mining.ipynb` (Part 3) | Data mining on the posts no rule fits: frequent sets, association rules, clustering | the post files, `rule_labels.csv`, the hashtag files | `mined_hashtags.csv`, `open_post_clusters.csv` | scikit-learn, mlxtend (about 2 minutes) |
| `Assignment2_post_categories_part4_classifier.ipynb` (Part 4) | Classifier for the open and low-confidence posts, the rule for small classes, the hand check, the final files | the post files, `rule_labels.csv`, `mined_hashtags.csv`, `open_post_clusters.csv`, the hashtag files, `hand_check_sample.csv`, `hand_check_done.csv` | `categories.csv`, `post_categories.csv`, `hand_check_human_50.csv` | scikit-learn (a few minutes) |

The notebooks are four parts of one analysis. The section numbers continue across them (1.1 to 1.10, 2.1 to 2.11, 3.1 to 3.10, 4.1 to 4.9).

The hand-check files are in `cleaned`: `hand_check_sample.csv` (the 200 posts drawn in the first run, with their group, the group's size and the first label), `hand_check_done.csv` (Claude's preliminary reading of them), `hand_check_human_50.csv` (50 of them for the human check; see section 4), the three readers' files (`hand_check_human_50_DC.csv`, `_SH.csv`, `_LES.csv`) and the settled result `hand_check_human_50_done.csv`.

---

## 2. How to run

1. Run the notebooks of Assignment 1 first. Assignment 2 reads their files from the `cleaned` folder.
2. Each notebook sets `PROJECT = Path("..")`, the parent of the notebook's folder, and reads and writes `PROJECT / "cleaned"`. Change that one line if your layout differs.
3. Keep `hand_check_sample.csv` and `hand_check_done.csv` in `cleaned` before running Part 4. Without the sample Part 4 draws a new one, which Claude's reading does not cover.
4. **Run the notebooks in order (Part 1 → 2 → 3 → 4)**, because each reads files written by the earlier ones:

```
Part 1 (profile)  →  Part 2 (rules)  →  Part 3 (mining)  →  Part 4 (classifier, final files)
                       rule_labels.csv    mined_hashtags.csv      categories.csv
                                          open_post_clusters.csv  post_categories.csv
```

5. Install the packages first: `pip install pandas numpy scikit-learn mlxtend`.

Assignments 1 and 2 allow any package. The ban on pandas-like packages applies to Assignments 4–6, so the code of Assignment 2 is not reused there.

The results are the same on every computer, with two small exceptions: the order of equal counts in "top N" lists, and the numbers of the K-Means clusters (`cluster 7`, …). The reading of the clusters does not change.

---

## 3. Results at a glance

### The 14 categories

One main category per post: 11 topics, plus Reactions, Other and No text. The full definitions are in `categories.csv` and in section 4.6 of Part 4.

| # | Category | What it holds | Posts | % of all posts |
|---|---|---|---|---|
| 1 | Election and January 6 | the 2020 election, fraud claims, ballots, voting machines, January 6 | 28,872 | 3.1 |
| 2 | Campaign and candidates | Trump, Harris, Vance, rallies, debates, endorsements, primaries | 69,851 | 7.5 |
| 3 | Biden, Democrats and the left | the administration, Obama, Clinton, Pelosi, liberals, woke | 66,323 | 7.1 |
| 4 | Justice, FBI and conspiracy theories | raids, trials, the DOJ, the deep state; Q, the cabal, globalists, the WEF | 48,510 | 5.2 |
| 5 | Foreign affairs and war | Ukraine, Russia, China, Israel, Iran, NATO, the military | 28,599 | 3.1 |
| 6 | Economy, energy and border | inflation, gas prices, taxes, crypto; immigration, cartels, fentanyl | 23,916 | 2.6 |
| 7 | COVID and health | the virus, vaccines, mandates, Fauci, big pharma | 16,612 | 1.8 |
| 8 | Faith, family and social issues | God, prayer, church; family, schools; abortion, guns, LGBT, race | 36,647 | 3.9 |
| 9 | Media, news links and big tech | mostly posts that share a news or video link; the media, big tech, censorship | 130,231 | 14.0 |
| 10 | Culture, sports and entertainment | sports, music, film, celebrities, games, memes | 38,368 | 4.1 |
| 11 | Community and greetings | follow trains, chat groups, thanks, greetings, holidays | 51,897 | 5.6 |
| 12 | Reactions | three words or fewer and no topic signal ("lol", "amen") | 151,770 | 16.3 |
| 13 | Other (general comment) | more than three words, no topic signal, no confident prediction | 226,231 | 24.3 |
| 14 | No text / media only | no usable text | 11,764 | 1.3 |

**The two broad categories.** *Media, news links and big tech* and *Other (general comment)* are the largest: 38.3% of all posts (14.0% and 24.3%), 38.5% of the server's posts, and 37.6% of the server's events (20.7% and 16.9%), or 41.0% of the 2022 events and 10.6% of the 2024 ones (Assignment 14, check C6).
- *Media* holds mostly posts whose content is a shared link: the text is the link, or a few words around it, and the linked page is not in the data, so the signal is the outlet, not the story.
- *Other* is the residual class by definition: more than three words, no topic signal, no confident prediction. Part 3 looked for hidden topics in it and found none (FP-Growth gives follow-train bundles and everyday word pairs; the texts form no clear clusters), and the classifier gives a topic only above probability 0.5, because a lower limit would assign topics to coin-flip posts.
- So both are kept as they are, not split by guesswork. Every per-category result (Assignments 9–11) lists them as rows of their own, so the eleven topics can be read without them, and the report states their share.

### What each part found

| Part | Main findings |
|---|---|
| 1 · Profile | Hashtags reach 21.4% of the 929,591 posts and any of hashtag, mention, link or place reaches 50.5%. Replies carry a signal in only 16.7% of cases, 2024 posts in 98.2%. The first keyword test matched 47% of its posts to two or more topics, so one main category needs a points system. A retruth carries exactly the text of its original (79,494 of 79,494 checked), so every post is labelled by its own text. Short posts get fewer likes (90th percentile 3 against 21). |
| 2 · Rules | Points per source (hashtag 2, community tag 3, domain 2, mention 2, strong word 2, weak word 1), at least 2 points, ties broken by the order of the categories. The lists were checked against their most frequent matches (for example `convention` also matched *unconventional*). Community tags no longer hide a topic named in the sentence: 4,844 posts move, and in a paired reading of 30 of them the new label was better in 23 and worse in 3 before a last refinement (none after). 505,712 posts (54.4%) get a topic, 151,770 (16.3%) are reactions, **260,345 (28.0%) no rule fits**, 11,764 have no text. |
| 3 · Mining | The open posts are 11-word comments, 7.2% of them copies. FP-Growth on hashtags and on words finds follow-train bundles and everyday word pairs, but no hidden topic. The texts form no clear clusters (silhouette 0.05–0.18, DBSCAN 48–74% noise). Only 4 of 30 clusters lean to a category, and 27 hashtag rules reach 1,095 open posts. **No new topic class; the remainder is Other.** |
| 4 · Classifier | Logistic regression on the words only (no links, emoji, mentions or hashtags) agrees best with the rule labels of three models (Test 1: 0.78; Test 2, train 2022 and test 2024: 0.51). These are agreement figures, not accuracy. It gives a topic to an open post only above probability 0.5: of 260,306 open posts with words, 28,305 get a topic by the model, 4,842 by model and cluster hint, 967 by a mined hashtag, and 226,192 stay Other. For the 68,856 low-confidence rule labels the model chooses between the rule's two best categories (letting it pick its own class was tested and did not help). |

### Where the final labels come from

| `category_source` | Posts |
|---|---|
| `rule` (including 151,770 reactions) | 588,626 |
| `default` (Other and No text) | 237,995 |
| `rule+model` | 68,856 |
| `model` | 28,305 |
| `model+cluster hint` | 4,842 |
| `mined hashtag` | 967 |

---

## 4. The hand check

200 posts were drawn once, in the first run, with a fixed seed: 40 rule labels, 30 low-confidence labels decided by the model, 50 open posts given a topic, 50 left as Other, 30 Reactions; copies left out. The same posts are used for the revision, so the two versions can be compared. A label "fits" if it is a reasonable main category for the post, "unclear" if it is arguable, and "no" if another category is clearly better.

The groups were drawn equally but are very different in size, so the **weighted** figure (each group counted by its size) is the estimate for the labels as a whole.

| Group (size) | First run: fit | Now: fit |
|---|---|---|
| Rule label, high or medium (267,271) | 70% | 75% |
| Low-confidence label, decided by the model (50,412) | 73% | 73% |
| Open post given a topic (22,735) | 84% | 82% |
| Left as Other (184,089) | 62% | 62% |
| Reactions (30,114) | 87% | 87% |
| **All 200, weighted by group size** | **69.1%** | **71.5%** |
| All 200, plain | 74.5% | 75.0% |

Now, 87.5% of the labels fit or are arguable. By kind: replies 81%, ordinary posts 71%, retruths 70%. The margin is about ±6 points (plain) to ±8 (weighted). Only 8 of the 200 labels changed with the revision (2 fitted before, 3 now).

**Claude's reading is a preliminary, AI-assisted judgement. It is not a human validation, and the report must say so; the human check below is the main check.** Both measure **plausibility**: whether a reader finds the label a reasonable main category for the post. There is no gold standard of correct labels, so this is agreement with human judgement, not accuracy.

**Human check (done 22 Nov).** Two teammates read `hand_check_human_50.csv` (10 posts per group, current labels) blind: reader A (Diandra) 66% fit, reader B (Selina) 70%; they agree on 35 of 50 (70%, Cohen's kappa 0.32). A third teammate (Leslie) reviewed reader A's file (a review, not a third blind reading). Settled verdicts: A = B → their verdict (35); A yes / B no → the reviewer's verdict (6, all yes); the other 9 → unclear. The result is in `cleaned/hand_check_human_50_done.csv` (with each reader's verdict and the rule used) and in section 4.8.

| | Human check (50) | Claude, the same 50 |
|---|---|---|
| Fit | **66%** | 78% |
| Fit or arguable | 84% | 88% |

Same verdict as Claude on 64% of the posts; most differences are Claude "yes" against human "unclear". Weighted by group size the human figure is 71% (indicative only), close to Claude's 71.5% on the 200. Low-confidence labels (4 of 10) and *Other* (5 of 10) are again the weakest groups. **The report quotes the human fit rate as the main check of plausibility** and Claude's reading as a larger, preliminary reading that agrees with it.

**Known limits** (to state in the report):
- **The human check is small:** 50 posts and two readers, who agreed on 70% (kappa 0.32, only fair agreement), and 9 of the 50 stayed *unclear* after settling. The 66% fit rate has a margin of about ±13 points, and the disagreements sit in the ambiguous posts: several topics in one post, a bare link, or everyday talk that could be *Other* or a topic.
- A post that is mostly a link gets the media or culture label of its domain, even when the topic is clear: *Media* is mostly "shares a link" (precision 0.22 in Test 2).
- The model's choice between a rule's two best categories is the weakest label source.
- About one post in six in *Other* had a better topic: the price of the 0.5 limit.
- The cluster hints of Part 3 depend on the clustering: in this run about 2,000 posts that praise Trump stay *Other* that a hint gave to *Campaign* in the first run.

---

## 5. Assumptions we made

The instructors left these choices to each group; the report states them as assumptions (see also [`DECISIONS.md`](../DECISIONS.md)).

- **One main category per post.** The warehouse adds numbers per category (Assignments 9, 10, 11, 17, 18), so one category per post keeps the cube additive. The runner-up and the confidence of the rules stay in `rule_labels.csv`.
- **Replies and retruths** are labelled by their own text. The kind of post (ordinary, reply, retruth) stays a separate attribute.
- **Reactions** are a separate class, so that *Other* stays definable.
- **No new topic from the mining.** The remainder is *Other*, a finding and not a failure: almost a quarter of the posts are everyday talk.
- **A topic from the classifier only above probability 0.5.** At that limit half of the posts of Test 2 are accepted and 74% of them agree with the rule labels; a higher limit leaves almost every open post as Other, a lower one gives a topic to 50–50 posts.
- **The rule for small classes.** A topic is merged into its closest neighbour if it holds under 2% of all posts **and** the classifier cannot tell it apart (F1 under 0.5 in Test 2). *Conspiracy theories and Q* (1.3%, F1 0.37) is merged into *Justice*. *COVID and health* (1.8%, F1 0.64) is kept. `MERGE` in section 4.6 of Part 4 applies the rule.
- **The word, hashtag and domain lists are made by hand** (about 700 hashtags and 170 domains were read) and were checked against their most frequent matches. The classifier's agreement with the rule labels is not accuracy, because the same words made the labels; the hand check is the test of how plausible the labels are to a reader.
- **Copies of a text** (10 or more times) are flagged (`same_text_count`) and left out of the training pool and of the hand-check sample.
- **202 posts hold page code** ("sensitive content p class text sm …") instead of a text. They are left as they are and fall into *Other*.

---

## 6. Two points for the report

- **The 2022 and 2024 posts are labelled in different ways.** 2024 posts were collected from hashtag pages and are labelled mostly through hashtags (91.3% get a topic), 2022 posts mostly through words (52.2%). The classifier narrowed the gap only a little. State this in the report, and do not read a change in a category's share between years (Assignments 17 and 18) as a change of the topic alone.
- **Guns, crime and police** is the one plausible extra class (3.8% of all posts contain the words), but 86% of those posts already have another topic or a reaction, so it stays out. Guns are part of *Faith, family and social issues*, crime and police of *Justice*.

---

## 7. How the data warehouse uses the files

| File | Rows | Use |
|---|---|---|
| `categories.csv` | 14 | The category dimension: `category_id`, `code`, `name`, `kind`, `definition`, `posts`, `% of all posts` |
| `post_categories.csv` | 929,591 | One row per post, the same posts as the post files: `post_id`, `category_id`, `category`, `category_source`, `confidence`, `model_probability`. In the warehouse (schema v6) `categories.csv` becomes `DIM_CATEGORY` (plus the unknown member −1), linked from every post and every event by `category_key`; `category_source`, `category_confidence` and `model_probability` are attributes of `DIM_POST` (`DECISIONS.md` W6) |
| `rule_labels.csv` | 929,591 | Intermediate file of Part 2: `post_id`, `rule_category`, `rule_score`, `second_category`, `second_score`, `margin`, `rule_confidence`, `community_override` |
| `mined_hashtags.csv` | 27 | Intermediate file of Part 3: hashtag rules found by association rules (`hashtag`, `category_code`, `labelled_posts`, `confidence`, `lift`, `open_posts`) |
| `open_post_clusters.csv` | 260,345 | Intermediate file of Part 3: `post_id`, `cluster`, `cluster_hint`, `same_text_count`, `cluster_words` |
| `hand_check_sample.csv` | 200 | The sample of the hand check: `post_id`, `stratum`, `stratum_posts`, `kind`, `scrape_year`, `category_source`, `first_label`, `text` |
| `hand_check_done.csv` | 208 | Claude's reading: `post_id`, `assigned` (the label read), `fits`, `better`; the 200 first-run labels and the 8 that changed |
| `hand_check_human_50.csv` | 50 | 10 posts per group with the current label (`assigned`), `fits` and `better` empty, for the human check |
| `hand_check_human_50_done.csv` | 50 | The settled human check: `fits`, `better`, each reader's verdict (`fits_DC`, `fits_SH`, `fits_LES`, with `better_*`), `LES_reviewed`, `settled_by` |

Posts are always joined by `post_id`, never by `external_id` alone.
