# Assignment 2: Post Categories

**Project:** Truth Social Events Data Warehouse · Decision Support Systems (801AA), Module II · University of Pisa

Assignment 2 asks for a set of **meaningful, clearly defined and interpretable categories for the posts**, based on their topics and/or other information in the dataset, defined by hand or with data mining. This folder holds the four Jupyter notebooks that build them. They read the cleaned files of Assignment 1 and write the category dimension the data warehouse needs (`categories.csv`) and the category of every post (`post_categories.csv`). Every notebook is saved with its outputs, so the results can be read without re-running anything.

---

## 1. What is in this folder

| Notebook | What it does | Reads (in `cleaned/`) | Writes (in `cleaned/`) | Needs |
|---|---|---|---|---|
| `Assignment2_post_categories.ipynb` (Part 1) | Profile: what do the posts offer to define categories with, and how far does each signal reach? | `posts_clean.csv`, `posts_arff_clean.csv`, `post_text_fields.csv`, `text_hashtags.csv`, `text_mentions.csv`, `text_urls.csv`, `text_places.csv`, `post_hashtags.csv`, `hashtag_items.csv` | nothing | pandas |
| `Assignment2_post_categories_part2_rules.ipynb` (Part 2) | Rule-based labels: hand-made lists of hashtags, domains, mentions and words, and a points system that gives **one main category per post** | the post files, `text_hashtags.csv`, `post_hashtags.csv`, `hashtag_items.csv`, `text_urls.csv`, `text_mentions.csv` | `rule_labels.csv` | pandas, numpy (about 5 minutes) |
| `Assignment2_post_categories_part3_mining.ipynb` (Part 3) | Data mining on the posts no rule fits: frequent sets, association rules, clustering | the post files, `rule_labels.csv`, the hashtag files | `mined_hashtags.csv`, `open_post_clusters.csv` | scikit-learn, mlxtend (about 2 minutes) |
| `Assignment2_post_categories_part4_classifier.ipynb` (Part 4) | Classifier for the open and low-confidence posts, the 2% rule, the hand check, the final files | the post files, `rule_labels.csv`, `mined_hashtags.csv`, `open_post_clusters.csv`, the hashtag files, `hand_check_done.csv` (optional) | `categories.csv`, `post_categories.csv`, `hand_check_sample.csv` | scikit-learn (a few minutes) |

The notebooks are four parts of one analysis. The section numbers continue across them (1.1 to 1.10, 2.1 to 2.10, 3.1 to 3.10, 4.1 to 4.9).

Besides the notebooks the folder holds `hand_check_done.csv`: our reading of the 200-post sample of Part 4 (see section 4).

---

## 2. How to run

1. Run the notebooks of Assignment 1 first. Assignment 2 reads their files from the `cleaned` folder.
2. Set the `OUT` path at the top of each notebook to your `cleaned` folder.
3. **Run the notebooks in order (Part 1 → 2 → 3 → 4)**, because each reads files written by the earlier ones:

```
Part 1 (profile)  →  Part 2 (rules)  →  Part 3 (mining)  →  Part 4 (classifier, final files)
                       rule_labels.csv    mined_hashtags.csv      categories.csv
                                          open_post_clusters.csv  post_categories.csv
```

4. Install the packages first: `pip install pandas numpy scikit-learn mlxtend`.
5. To run Part 4 with the hand check, put `hand_check_done.csv` in `cleaned`. Without it the notebook runs and says that the hand-check result is not available.

Assignments 1 and 2 allow any package. The ban on pandas-like packages applies to Assignments 4–6, so the code of Assignment 2 is not reused there.

The results are the same on every computer, with two small exceptions: the order of equal counts in "top N" lists, and the numbers of the K-Means clusters (`cluster 7`, …). The reading of the clusters does not change. The runs on two machines gave identical outputs.

---

## 3. Results at a glance

### The 14 categories

One main category per post: 11 topics, plus Reactions, Other and No text. The definitions are in `categories.csv` and in section 4.6 of Part 4.

| # | Category | Kind | Posts | % of all posts |
|---|---|---|---|---|
| 1 | Election and January 6 | topic | 28,373 | 3.1 |
| 2 | Campaign and candidates | topic | 71,824 | 7.7 |
| 3 | Biden, Democrats and the left | topic | 64,823 | 7.0 |
| 4 | Justice, FBI and conspiracy theories | topic | 47,404 | 5.1 |
| 5 | Foreign affairs and war | topic | 28,109 | 3.0 |
| 6 | Economy, energy and border | topic | 23,799 | 2.6 |
| 7 | COVID and health | topic | 16,496 | 1.8 |
| 8 | Faith, family and values | topic | 35,052 | 3.8 |
| 9 | Media and news links | topic | 129,418 | 13.9 |
| 10 | Culture, sports and entertainment | topic | 40,527 | 4.4 |
| 11 | Community and greetings | topic | 56,815 | 6.1 |
| 12 | Reactions | reaction | 151,676 | 16.3 |
| 13 | Other (general comment) | other | 223,511 | 24.0 |
| 14 | No text / media only | no text | 11,764 | 1.3 |

*Reactions* are posts of three words or fewer (without emoji, links and tags) with no topic signal, such as "lol" or "amen". *Other* is usable text of more than three words with no topic signal and no confident prediction.

### What each part found

| Part | Main findings |
|---|---|
| 1 · Profile | Hashtags reach 21.4% of the 929,591 posts and any of hashtag, mention, link or place reaches 50.5%. Replies carry a signal in only 16.7% of cases, 2024 posts in 98.2%. The first keyword test matched 47% of its posts to two or more topics, so one main category needs a points system. A retruth carries exactly the text of its original (79,494 of 79,494 checked), so every post is labelled by its own text. |
| 2 · Rules | Points per source (hashtag 2, community tag 3, domain 2, mention 2, strong word 2, weak word 1), at least 2 points, ties broken by the order of the categories. 511,181 posts (55.0%) get a topic, 151,676 (16.3%) are reactions, **254,970 (27.4%) no rule fits**, 11,764 have no text. Confidence of the labelled posts: 27.8% high, 57.7% medium, 14.6% low. |
| 3 · Mining | The open posts are 11-word comments, 7.2% of them copies. FP-Growth on hashtags and on words finds follow-train bundles and everyday word pairs, but no hidden topic. The texts form no clear clusters (silhouette 0.06–0.18, DBSCAN 48–73% noise). Only 3 of 30 clusters lean to a category, and 32 hashtag rules (3 more rejected by hand) reach 1,168 open posts. **No new topic class; the remainder is Other.** |
| 4 · Classifier | Logistic regression on the words only (no links, emoji, mentions or hashtags) is the best of three models (Test 1: accuracy 0.77, Test 2, train 2022 and test 2024: 0.47). It gives a topic to an open post only above probability 0.5. Of 254,931 open posts with words, 25,297 get a topic by the model, 5,133 by model and cluster hint, 1,029 by a mined hashtag, and 223,472 stay Other. For the 69,846 low-confidence rule labels the model chooses between the rule's two best categories. |

### Where the final labels come from

| `category_source` | Posts |
|---|---|
| `rule` (including 151,676 reactions) | 593,011 |
| `default` (Other and No text) | 235,275 |
| `rule+model` | 69,846 |
| `model` | 25,297 |
| `model+cluster hint` | 5,133 |
| `mined hashtag` | 1,029 |

---

## 4. The hand check

200 posts were drawn with a fixed seed (40 rule labels, 30 low-confidence labels decided by the model, 50 open posts given a topic, 50 left as Other, 30 Reactions; copies left out) and read one by one. A label "fits" if it is a reasonable main category for the post, "unclear" if it is arguable, and "no" if another category is clearly better.

| Group | Fit | Wrong |
|---|---|---|
| Reactions (30) | 87% | 3 |
| Open post given a topic (50) | 84% | 4 |
| Low-confidence label, decided by the model (30) | 73% | 7 |
| Rule label, high or medium confidence (40) | 70% | 5 |
| Left as Other (50) | 62% | 8 |
| **All 200** | **74% (149)** | **27 (14%)** |

86% of the labels fit or are arguable. By kind: replies 81%, ordinary posts 72%, retruths 63%. The margin with 200 posts is about ±6 points.

**The reading is a first judgement made by Claude (read twice, no verdict changed). The team should read the 200 posts again, correct `hand_check_done.csv` and re-run section 4.8; the report should quote the corrected figure.**

**Known limits found by the hand check** (to state in the report; nothing was changed because of them):
- Community hashtags (`#truthtrains`) and weak greeting words ("welcome", "thank") can outweigh a clear topic and give *Community*.
- A post that is mostly a link gets the media or culture label of its domain, even when the topic is clear.
- The model's choice between a rule's two best categories is the weakest label source.
- About one post in six in *Other* had a better topic: the price of the 0.5 limit.

---

## 5. Assumptions we made

All of these are **provisional** and can be changed if the instructors say otherwise.

- **One main category per post.** The warehouse adds numbers per category (Assignments 9, 10, 11, 17, 18), so one category per post keeps the cube additive. The runner-up and the confidence of the rules stay in `rule_labels.csv`.
- **Replies and retruths** are labelled by their own text. The kind of post (ordinary, reply, retruth) stays a separate attribute.
- **Reactions** are a separate class, so that *Other* stays definable.
- **No new topic from the mining.** The remainder is *Other*, a finding and not a failure: almost a quarter of the posts are everyday talk.
- **A topic from the classifier only above probability 0.5.** At that limit half of the posts of Test 2 are accepted and 69% of them agree with the rule labels; a higher limit leaves almost every open post as Other, a lower one gives a topic to 50–50 posts.
- **The 2% rule.** A topic under about 2% of the posts is merged into its closest neighbour if the classifier confuses it. *Conspiracy theories and Q* (1.3%, precision 0.33 and recall 0.37 in Test 2) is merged into *Justice*. *COVID and health* (1.8%) is kept: it is the best separated topic and has a subject of its own. `MERGE` in section 4.6 of Part 4 is the one place to change this.
- **The word, hashtag and domain lists are made by hand** (about 700 hashtags and 170 domains were read). The accuracy of the classifier against the rule labels is therefore too high, because the same words made the labels; the hand check is the real test.
- **Copies of a text** (10 or more times) are flagged (`same_text_count`) and left out of the training pool and of the hand-check sample.
- **202 posts hold page code** ("sensitive content p class text sm …") instead of a text. They are left as they are and fall into *Other*.

---

## 6. Open points

- **The 2022 and 2024 posts are labelled in different ways.** 2024 posts were collected from hashtag pages and are labelled mostly through hashtags (91.4% get a topic), 2022 posts mostly through words (52.5%). The classifier narrowed the gap only a little. State this in the report, and do not read a change in a category's share between years (Assignments 17 and 18) as a change of the topic alone.
- **COVID at 1.8%:** keep it, or merge it too (strict reading of the 2% rule)?
- **Optional, after Assignment 3:** lower the weight of `#truthtrain` and greeting words in the Community points, and keep the rule's best category unless the model gives the runner-up at least 0.5. This needs Parts 2 and 4 to be re-run.
- **Guns, crime and police** is the one plausible extra class (3.8% of all posts contain the words), but 86% of those posts already have another topic or a reaction, so it stays out.

---

## 7. How the data warehouse uses the files

| File | Rows | Use |
|---|---|---|
| `categories.csv` | 14 | The category dimension: `category_id`, `code`, `name`, `kind`, `definition`, `posts`, `% of all posts` |
| `post_categories.csv` | 929,591 | One row per post, the same posts as the post files: `post_id`, `category_id`, `category`, `category_source`, `confidence`, `model_probability`. The posts fact table gets `category_id`; `category_source` and `confidence` can stay in the post table as attributes |
| `rule_labels.csv` | 929,591 | Intermediate file of Part 2: `post_id`, `rule_category`, `rule_score`, `second_category`, `second_score`, `margin`, `rule_confidence` |
| `mined_hashtags.csv` | 32 | Intermediate file of Part 3: hashtag rules found by association rules (`hashtag`, `category_code`, `labelled_posts`, `confidence`, `lift`, `open_posts`) |
| `open_post_clusters.csv` | 254,970 | Intermediate file of Part 3: `post_id`, `cluster`, `cluster_hint`, `same_text_count`, `cluster_words` |
| `hand_check_sample.csv` | 200 | The sample of the hand check: `post_id`, `stratum`, `kind`, `scrape_year`, `category_source`, `assigned`, `fits`, `better`, `text` |

Posts are always joined by `post_id`, never by `external_id` alone.
