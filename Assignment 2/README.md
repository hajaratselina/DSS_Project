# Assignment 2: Post categories

**Project:** Truth Social Events Data Warehouse, Decision Support Systems (801AA), Module II, University of Pisa

**In short:** we needed categories for the posts that mean something and are easy to read. Each post gets one of 14: 11 topics, plus Reactions, Other and No text. We built them with rules, data mining and a classifier. In the human check of 50 labels by all three of us, 66% fit and 84% fit or are arguable. Two broad categories, *Other* and *Media*, hold 38% of the posts (see *The two broad categories* below).

The assignment asks for **meaningful, clearly defined and interpretable categories for the posts**, based on their topics and/or other information in the data, defined by hand or with data mining. The four notebooks here build them. They read the cleaned files from Assignment 1 and write what the warehouse needs: the category table (`categories.csv`) and the category of every post (`post_categories.csv`). They're all saved with their outputs, so you can read the results without running anything.

*Changes after the team's reviews:* on 15 November we checked the word lists against their most frequent matches, stopped community tags from hiding a topic named in the sentence, renamed two categories and widened all the definitions to match the lists, added a test-based rule for small classes, reported the classifier scores as agreement with the rules rather than accuracy, and weighted the hand check by group size. On 22 November we did the human check of 50 posts (section 4). On 1 December we described both hand checks as checks of plausibility, with their limits.

---

## 1. What's in this folder

| Notebook | What it does | Reads (in `cleaned/`) | Writes (in `cleaned/`) | Needs |
|---|---|---|---|---|
| `Assignment2_post_categories.ipynb` (Part 1) | Profile: what do the posts give us to build categories from, and how far does each signal reach? | `posts_clean.csv`, `posts_arff_clean.csv`, `post_text_fields.csv`, `text_hashtags.csv`, `text_mentions.csv`, `text_urls.csv`, `text_places.csv`, `post_hashtags.csv`, `hashtag_items.csv` | nothing | pandas |
| `Assignment2_post_categories_part2_rules.ipynb` (Part 2) | Rule-based labels: hand-made lists of hashtags, domains, mentions and words, and a points system that gives **one main category per post** | the post files, `text_hashtags.csv`, `post_hashtags.csv`, `hashtag_items.csv`, `text_urls.csv`, `text_mentions.csv` | `rule_labels.csv` | pandas, numpy (about 5 minutes) |
| `Assignment2_post_categories_part3_mining.ipynb` (Part 3) | Data mining on the posts no rule fits: frequent sets, association rules, clustering | the post files, `rule_labels.csv`, the hashtag files | `mined_hashtags.csv`, `open_post_clusters.csv` | scikit-learn, mlxtend (about 2 minutes) |
| `Assignment2_post_categories_part4_classifier.ipynb` (Part 4) | A classifier for the open and low-confidence posts, the rule for small classes, the hand check, the final files | the post files, `rule_labels.csv`, `mined_hashtags.csv`, `open_post_clusters.csv`, the hashtag files, `hand_check_sample.csv`, `hand_check_done.csv` | `categories.csv`, `post_categories.csv`, `hand_check_human_50.csv` | scikit-learn (a few minutes) |

The four notebooks are one analysis split in four, so the section numbers carry on across them (1.1 to 1.10, 2.1 to 2.11, 3.1 to 3.10, 4.1 to 4.9).

The hand-check files are in `cleaned`: `hand_check_sample.csv` (the 200 posts drawn in the first run, with their group, the group's size and the first label), `hand_check_done.csv` (the AI-assisted first reading of them, done with Claude), `hand_check_human_50.csv` (50 of them for the human check, see section 4), the three readers' files (`hand_check_human_50_DC.csv`, `_SH.csv`, `_LES.csv`) and the settled result `hand_check_human_50_done.csv`.

---

## 2. How to run

1. Run the Assignment 1 notebooks first. Assignment 2 reads their files from `cleaned`.
2. Each notebook sets `PROJECT = Path("..")` and reads and writes `PROJECT / "cleaned"`. If your layout is different, change that line.
3. Keep `hand_check_sample.csv` and `hand_check_done.csv` in `cleaned` before running Part 4. Without the sample, Part 4 draws a new one that the first reading doesn't cover.
4. **Run the notebooks in order (Part 1 -> 2 -> 3 -> 4)**, since each one reads what the previous ones wrote:

```
Part 1 (profile)  →  Part 2 (rules)  →  Part 3 (mining)  →  Part 4 (classifier, final files)
                       rule_labels.csv    mined_hashtags.csv      categories.csv
                                          open_post_clusters.csv  post_categories.csv
```

5. Install the packages first: `pip install pandas numpy scikit-learn mlxtend`.

Assignments 1 and 2 allow any package. The no-pandas rule is for Assignments 4-6, so we don't reuse this code there.

The results are the same on any computer, with two small exceptions: the order of tied counts in "top N" lists, and the numbers of the K-Means clusters (`cluster 7`, ...). What the clusters mean doesn't change.

---

## 3. Results at a glance

### The 14 categories

One main category per post: 11 topics, plus Reactions, Other and No text. The full definitions are in `categories.csv` and in section 4.6 of Part 4.

| # | Category | What's in it | Posts | % of all posts |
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

**The two broad categories.** *Media, news links and big tech* and *Other (general comment)* are the biggest: 38.3% of all posts (14.0% and 24.3%), 38.5% of the server's posts, and 37.6% of the server's events (20.7% and 16.9%), which is 41.0% of the 2022 events and 10.6% of the 2024 ones (Assignment 14, check C6).
- *Media* is mostly posts whose content is a shared link: the text is the link, or a few words around it, and we don't have the linked page, so what the label picks up is the outlet rather than the story.
- *Other* is the leftover class by definition: more than three words, no topic signal, no confident prediction. In Part 3 we looked for hidden topics in it and didn't find any (FP-Growth gives follow-train bundles and everyday word pairs, and the texts don't form clear clusters). The classifier only gives a topic above probability 0.5, because a lower limit would assign topics to coin-flip posts.
- So we keep both as they are rather than splitting them by guesswork. Every per-category result (Assignments 9-11) lists them as their own rows, so the eleven topics can be read without them, and the report gives their share.

### What each part found

| Part | Main findings |
|---|---|
| 1; Profile | Hashtags reach 21.4% of the 929,591 posts, and at least one of hashtag, mention, link or place reaches 50.5%. Replies carry a signal in only 16.7% of cases, 2024 posts in 98.2%. Our first keyword test matched 47% of its posts to two or more topics, so to get one main category we need a points system. A retruth has exactly its original's text (79,494 of 79,494 checked), so every post is labelled by its own text. Short posts get fewer likes (90th percentile 3 vs 21). |
| 2; Rules | Points per source (hashtag 2, community tag 3, domain 2, mention 2, strong word 2, weak word 1), at least 2 points, ties broken by category order. We checked the lists against their most frequent matches (for example `convention` was also matching *unconventional*). Community tags no longer hide a topic named in the sentence: 4,844 posts move, and when we read 30 of them side by side the new label was better in 23 and worse in 3 before a last fix (none after). 505,712 posts (54.4%) get a topic, 151,770 (16.3%) are reactions, **no rule fits 260,345 (28.0%)**, and 11,764 have no text. |
| 3; Mining | The open posts are 11-word comments, 7.2% of them copies. FP-Growth on hashtags and on words finds follow-train bundles and everyday word pairs, but no hidden topic. The texts don't form clear clusters (silhouette 0.05-0.18, DBSCAN 48-74% noise). Only 4 of 30 clusters lean towards a category, and 27 hashtag rules reach 1,095 open posts. **So no new topic class; what's left is Other.** |
| 4; Classifier | Logistic regression on the words only (no links, emoji, mentions or hashtags) agrees best with the rule labels of the three models we tried (Test 1: 0.78; Test 2, trained on 2022 and tested on 2024: 0.51). These are agreement figures, not accuracy. It only gives an open post a topic above probability 0.5: of 260,306 open posts with words, 28,305 get a topic from the model, 4,842 from the model plus a cluster hint, 967 from a mined hashtag, and 226,192 stay Other. For the 68,856 low-confidence rule labels, the model picks between the rule's two best categories (we tried letting it pick any class and it didn't help). |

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

We drew 200 posts once, in the first run, with a fixed seed: 40 rule labels, 30 low-confidence labels decided by the model, 50 open posts given a topic, 50 left as Other, and 30 Reactions (copies left out). We reuse the same posts for the revision, so the two versions can be compared. A label "fits" if it's a reasonable main category for the post, is "unclear" if it's arguable, and is "no" if another category is clearly better.

We drew the same number from each group, but the groups are very different in size, so the **weighted** figure (each group counted by its size) is the estimate for the labels overall.

| Group (size) | First run: fit | Now: fit |
|---|---|---|
| Rule label, high or medium (267,271) | 70% | 75% |
| Low-confidence label, decided by the model (50,412) | 73% | 73% |
| Open post given a topic (22,735) | 84% | 82% |
| Left as Other (184,089) | 62% | 62% |
| Reactions (30,114) | 87% | 87% |
| **All 200, weighted by group size** | **69.1%** | **71.5%** |
| All 200, plain | 74.5% | 75.0% |

Now 87.5% of the labels fit or are arguable. By kind of post: replies 81%, ordinary posts 71%, retruths 70%. The margin is about ±6 points (plain) to ±8 (weighted). Only 8 of the 200 labels changed with the revision (2 fitted before, 3 now).

**The reading of the 200 posts above is a first, AI-assisted pass (done with Claude), not a human validation, and the report says so. The human check below is the main check.** Both measure **plausibility**: whether a reader finds the label a reasonable main category for the post. There's no gold standard of correct labels, so this is agreement with human judgement, not accuracy.

**Human check (done 22 Nov).** All three of us did the hand check on `hand_check_human_50.csv` (10 posts per group, current labels). Reader A (Diandra) and reader B (Selina) read it blind: A found 66% fit, B 70%, and they agreed on 35 of 50 (70%, Cohen's kappa 0.32). Leslie, the third reader, went through the 50 posts starting from reader A's file, so her verdicts aren't independent of A's. How we settled the verdicts: if A = B, their verdict (35); if A said yes and B no, Leslie's verdict (6, all yes); the other 9 are unclear. The result is in `cleaned/hand_check_human_50_done.csv` (with each reader's verdict and the rule used) and in section 4.8.

| | Human check (50) | AI reading, same 50 |
|---|---|---|
| Fit | **66%** | 78% |
| Fit or arguable | 84% | 88% |

Same verdict as the AI reading on 64% of the posts; most differences are the AI reading saying "yes" where we said "unclear". Weighted by group size, the human figure is 71% (only a rough indication), close to the AI reading's 71.5% on the 200. Low-confidence labels (4 of 10) and *Other* (5 of 10) are again the weakest groups. **In the report we quote the human fit rate as the main check of plausibility**, with the AI reading as a bigger first pass that agrees with it.

**Limits** (to state in the report):
- **The human check is small:** 50 posts, and the two blind readers agreed on 70% (kappa 0.32, only fair agreement), and 9 of the 50 stayed *unclear* after settling. The 66% has a margin of about ±13 points, and the disagreements are on the ambiguous posts: several topics in one post, a bare link, or everyday talk that could be *Other* or a topic.
- A post that's mostly a link gets the media or culture label of its domain, even when the topic is clear: *Media* is mostly "shares a link" (precision 0.22 in Test 2).
- The model's choice between a rule's two best categories is the weakest source of labels.
- About one post in six in *Other* had a better topic; that's the price of the 0.5 limit.
- Part 3's cluster hints depend on the clustering: in this run about 2,000 posts praising Trump stay *Other*, where a hint put them in *Campaign* in the first run.

---

## 5. Assumptions we made

The instructors left these choices to each group; the report states them as assumptions (see also [`DECISIONS.md`](../DECISIONS.md)).

- **One main category per post.** The warehouse adds up numbers per category (Assignments 9, 10, 11, 17, 18), so one category per post keeps the cube additive. The runner-up and the rules' confidence stay in `rule_labels.csv`.
- **Replies and retruths** are labelled by their own text. The kind of post (ordinary, reply, retruth) stays a separate attribute.
- **Reactions** get their own class, so that *Other* stays definable.
- **No new topic from the mining.** What's left is *Other*. That's a finding in itself: almost a quarter of the posts are everyday talk.
- **The classifier only gives a topic above probability 0.5.** At that limit, half the posts in Test 2 are accepted and 74% of them agree with the rule labels. A higher limit leaves almost every open post as Other. A lower one gives a topic to 50-50 posts.
- **The rule for small classes.** A topic is merged into its closest neighbour if it has under 2% of all posts **and** the classifier can't tell it apart (F1 under 0.5 in Test 2). *Conspiracy theories and Q* (1.3%, F1 0.37) is merged into *Justice*. *COVID and health* (1.8%, F1 0.64) stays. `MERGE` in section 4.6 of Part 4 applies the rule.
- **The word, hashtag and domain lists are hand-made** (we read about 700 hashtags and 170 domains) and checked against their most frequent matches. The classifier's agreement with the rule labels isn't accuracy, because the same words made the labels. The hand check is what tests how plausible the labels are to a reader.
- **Copies of a text** (10 or more times) are flagged (`same_text_count`) and kept out of the training pool and the hand-check sample.
- **202 posts have page code** ("sensitive content p class text sm ...") instead of text. We leave them as they are, and they end up in *Other*.

---

## 6. Two points for the report

- **2022 and 2024 posts are labelled differently.** The 2024 posts were collected from hashtag pages and get labelled mostly through hashtags (91.3% get a topic). The 2022 posts mostly through words (52.2%). The classifier only narrowed the gap a little. We should say this in the report, and not read a change in a category's share between years (Assignments 17 and 18) as just a change in the topic.
- **Guns, crime and police** is the one extra class that could make sense (3.8% of all posts contain those words), but 86% of those posts already have another topic or are reactions, so we left it out. Guns are part of *Faith, family and social issues*. Crime and police are part of *Justice*.

---

## 7. How the warehouse uses the files

| File | Rows | Use |
|---|---|---|
| `categories.csv` | 14 | The category dimension: `category_id`, `code`, `name`, `kind`, `definition`, `posts`, `% of all posts` |
| `post_categories.csv` | 929,591 | One row per post, the same posts as the post files: `post_id`, `category_id`, `category`, `category_source`, `confidence`, `model_probability`. In the warehouse (schema v6), `categories.csv` becomes `DIM_CATEGORY` (plus the unknown member -1), linked from every post and every event by `category_key`; `category_source`, `category_confidence` and `model_probability` are attributes of `DIM_POST` (`DECISIONS.md` W6) |
| `rule_labels.csv` | 929,591 | In-between file from Part 2: `post_id`, `rule_category`, `rule_score`, `second_category`, `second_score`, `margin`, `rule_confidence`, `community_override` |
| `mined_hashtags.csv` | 27 | In-between file from Part 3: hashtag rules found by association rules (`hashtag`, `category_code`, `labelled_posts`, `confidence`, `lift`, `open_posts`) |
| `open_post_clusters.csv` | 260,345 | In-between file from Part 3: `post_id`, `cluster`, `cluster_hint`, `same_text_count`, `cluster_words` |
| `hand_check_sample.csv` | 200 | The hand-check sample: `post_id`, `stratum`, `stratum_posts`, `kind`, `scrape_year`, `category_source`, `first_label`, `text` |
| `hand_check_done.csv` | 208 | The AI-assisted reading: `post_id`, `assigned` (the label read), `fits`, `better`; the 200 first-run labels and the 8 that changed |
| `hand_check_human_50.csv` | 50 | 10 posts per group with the current label (`assigned`), `fits` and `better` empty, for the human check |
| `hand_check_human_50_done.csv` | 50 | The settled human check: `fits`, `better`, each reader's verdict (`fits_DC`, `fits_SH`, `fits_LES`, with `better_*`), `LES_reviewed`, `settled_by` |

We always join posts by `post_id`, never by `external_id` alone.

## 8. Final check

The labels are checked in the notebooks and by hand (section 4). `Assignment7_assumption_checks.sql` read them back from the final warehouse: the posts per `category_source` match the table in section 3 (588,626 + 237,995 + 68,856 + 28,305 + 4,842 + 967 = 929,591, plus the unknown post), and every post created on the server has a category (`Assignment7_check_facts.sql`). Nothing changed.
