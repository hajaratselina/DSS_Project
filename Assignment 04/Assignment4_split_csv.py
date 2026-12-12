"""Assignment 4: split the cleaned data into one CSV per warehouse table (schema v6).

Truth Social events data warehouse, group 21. Standard library only (no pandas-like packages),
Python 3.9 or newer (run on 3.12.7). The same code as the notebook Assignment4_split_csv.ipynb, which explains every
step and holds the results of the run. Reads the folder `cleaned` (Assignments 1 and 2) and writes
the folder `dw_csv` with the 8 CSVs of Assignment3_DataWarehouse_v6.sql:

    dim_event_type  dim_time  dim_category  dim_flags  dim_user  dim_post  fact_events  dim_date

v6 (28 Nov 2026, DECISION_LOG.md L-01 to L-10): date and hour keys in US Eastern time; placeholder
dates and hours -> -1; media_known and flags_key on the facts, dim_flags; same_account_as for shared
usernames; part_of_day nested in day_night; quarter_key and season_key.

Usage (from the folder `Assignment 04`):   python Assignment4_split_csv.py
"""
import csv
import os
import sys
import time
from collections import Counter, defaultdict
from datetime import date, datetime, timedelta
from pathlib import Path

PROJECT = Path(__file__).resolve().parent / ".."                     # the folder that holds `cleaned` (as in the other notebooks)
CLEANED = PROJECT / "cleaned"
OUT = PROJECT / "dw_csv"
OUT.mkdir(exist_ok=True)
csv.field_size_limit(min(sys.maxsize, 2 ** 31 - 1))   # post texts can be long

UNKNOWN = -1
TRUMP_USER_ID = 27                    # realDonaldTrump (Assignment 1, cross-file 1.11)
TWIN_ACCOUNTS = {38288: 97, 24290: 1173, 44151: 6364, 40049: 7838}   # second id -> first id (W5)
EVENT_TYPES = [                       # code, name, description
    ("CR", "creation", "A post (ordinary, reply or retruth) is created"),
    ("LI", "like", "A user likes a post"),
    ("RET", "retruth", "A user retruths (reposts) a post"),
    ("REP", "reply", "A user replies to a post"),
]
SIZE_KB = {"JPG": 400, "PNG": 2048, "GIF": 10240}   # size estimates of Assignment 16
DAY_NAMES = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
MONTH_NAMES = ["January", "February", "March", "April", "May", "June", "July",
               "August", "September", "October", "November", "December"]
SEASON_NUMBER = {"Winter": 1, "Spring": 2, "Summer": 3, "Autumn": 4}   # order inside season_key (L-08)
FLAGS = [(r, d, c, m) for m in (0, 1) for c in (0, 1) for d in (0, 1) for r in (0, 1)]   # 16 flag combinations (L-09)


def read_rows(name, folder=CLEANED):
    """Stream a CSV as dicts (the cleaned files are UTF-8; utf-8-sig also strips a BOM)."""
    with open(Path(folder) / name, newline="", encoding="utf-8-sig") as f:
        for row in csv.DictReader(f):
            yield row


class Writer:
    """csv.writer with the L5 conventions and a row counter."""
    def __init__(self, name, header):
        self.path = OUT / (name + ".csv")
        self.f = open(self.path, "w", newline="", encoding="utf-8")
        self.w = csv.writer(self.f)
        self.w.writerow(header)
        self.name, self.header, self.rows = name, header, 0

    def write(self, row):
        self.w.writerow(["" if v is None else v for v in row])
        self.rows += 1

    def close(self):
        self.f.close()
        tables[self.name] = self


def to_int(value):
    """'27', '27.0', ' 27 ' -> 27; '' / 'nan' / None -> None."""
    if value is None:
        return None
    value = str(value).strip()
    if value == "" or value.lower() in ("nan", "none", "null"):
        return None
    try:
        return int(value)
    except ValueError:
        return int(float(value))


def to_flag(value):
    """'1', 't', 'true', 'True', '1.0' -> 1; anything else -> 0."""
    return 1 if str(value).strip().lower() in ("1", "1.0", "t", "true", "yes") else 0


def to_float(value):
    value = (value or "").strip()
    return None if value == "" or value.lower() == "nan" else float(value)


def parse_time(value):
    """Accepts 'YYYY-MM-DD', 'YYYY-MM-DD HH:MM:SS', with fractions, 'T' and a UTC offset."""
    value = (value or "").strip()
    if value == "" or value.lower() == "nan":
        return None
    value = value.replace("T", " ")
    for suffix in ("+00:00", "Z", " UTC"):
        if value.endswith(suffix):
            value = value[: -len(suffix)]
    for fmt in ("%Y-%m-%d %H:%M:%S.%f", "%Y-%m-%d %H:%M:%S", "%Y-%m-%d %H:%M", "%Y-%m-%d"):
        try:
            return datetime.strptime(value, fmt)
        except ValueError:
            pass
    raise ValueError("unknown time format: " + value)


def fmt_time(t):
    return None if t is None else t.strftime("%Y-%m-%d %H:%M:%S.") + "%03d" % (t.microsecond // 1000)


def to_eastern(t):
    """UTC (naive) -> US Eastern time (naive), with US daylight saving (rule since 2007; L-07):
    UTC-4 from the second Sunday of March 07:00 UTC to the first Sunday of November 06:00 UTC, else UTC-5.
    Written out so that no time-zone database is needed (Windows Python has none); checked against zoneinfo."""
    march = datetime(t.year, 3, 8)               # the second Sunday of March falls on the 8th-14th
    dst_start = march + timedelta(days=(6 - march.weekday()) % 7, hours=7)
    november = datetime(t.year, 11, 1)           # the first Sunday of November falls on the 1st-7th
    dst_end = november + timedelta(days=(6 - november.weekday()) % 7, hours=6)
    return t - timedelta(hours=4 if dst_start <= t < dst_end else 5)


def date_key(d):
    return d.year * 10000 + d.month * 100 + d.day


def season_of(d):
    """Meteorological season and season-year (December counts with the following winter)."""
    m = d.month
    if m in (12, 1, 2):
        return "Winter", d.year + 1 if m == 12 else d.year
    if m in (3, 4, 5):
        return "Spring", d.year
    if m in (6, 7, 8):
        return "Summer", d.year
    return "Autumn", d.year


def day_night(hour):
    return "Night" if hour >= 20 or hour < 8 else "Day"


def part_of_day(hour):
    """Nested in day_night (L-03): Morning 08-11, Afternoon 12-15, Evening 16-19, Night 20-07."""
    if hour >= 20 or hour < 8:
        return "Night"
    return ("Morning", "Afternoon", "Evening")[(hour - 8) // 4]


tables = {}          # every table written: name -> Writer (rows, header, path)
counts = Counter()   # problems met on the way, printed in 4.9
dates = set()        # every calendar day used by posts and events (for dim_date, 4.8)
START = time.time()
print("reading from", CLEANED.name, "| writing to", OUT.name, "(folders next to `Assignment 04`)")
missing = [n for n in ["categories.csv", "post_categories.csv", "users_clean.csv", "posts_clean.csv",
                       "posts_arff_clean.csv", "post_id_map.csv", "quotes_clean.csv", "media_items.csv",
                       "post_media.csv", "text_hashtags.csv", "post_hashtags.csv", "hashtag_items.csv",
                       "events_clean.csv"] if not (CLEANED / n).exists()]
print("missing files:", missing or "none")

w = Writer("dim_event_type", ["event_type_key", "event_type_code", "event_type_name", "description"])
event_type_key = {}
for k, (code, name, desc) in enumerate(EVENT_TYPES, start=1):
    w.write([k, code, name, desc]); event_type_key[code] = k
w.close()

w = Writer("dim_time", ["time_key", "hour", "hour_label", "day_night", "part_of_day"])
w.write([UNKNOWN, -1, "Unknown", "Unknown", "Unknown"])
for h in range(24):
    w.write([h, h, "%02d:00" % h, day_night(h), part_of_day(h)])
w.close()

w = Writer("dim_category", ["category_key", "category_id", "category_code", "category_name",
                            "category_kind", "definition"])
w.write([UNKNOWN, UNKNOWN, "unknown", "Unknown", "unknown", "Post without a category"])
category_key = {}
for r in read_rows("categories.csv"):
    cid = to_int(r["category_id"])
    category_key[cid] = cid                      # key = the stable id 1-14 of Assignment 2
    w.write([cid, cid, r["code"], r["name"], r["kind"], r["definition"]])
w.close()

print("event types:", event_type_key)
print("hours: 24 + unknown | night hours:", [h for h in range(24) if day_night(h) == "Night"])
print("categories:", len(category_key), "+ unknown")

w = Writer("dim_flags", ["flags_key", "is_repeat", "dominant_post", "post_created", "media_known",
                         "repeat_label", "dominant_label", "created_label", "media_label"])
for rep_, dom_, cre_, med_ in FLAGS:                 # flags_key = is_repeat + 2*dominant + 4*created + 8*media known
    w.write([rep_ + 2 * dom_ + 4 * cre_ + 8 * med_, rep_, dom_, cre_, med_, ("First time", "Repeat")[rep_],
             ("Other post", "Dominant post")[dom_], ("Other event", "Post creation")[cre_],
             ("Media unknown", "Media known")[med_]])
w.close()
print("event flags:", tables["dim_flags"].rows, "combinations (junk dimension, L-09)")

w = Writer("dim_user", ["user_key", "user_id", "username", "follower_count", "following_count",
                        "created_month", "is_profiled", "counts_unreliable", "same_account_as", "is_unknown"])
w.write([UNKNOWN, None, "Unknown", None, None, None, 0, 0, None, 1])
ids_of_name = defaultdict(set)                   # exact username -> its user ids
for r in read_rows("users_clean.csv"):
    name, uid = (r.get("username") or "").strip(), to_int(r["user_id"])
    if name and uid is not None:
        ids_of_name[name].add(uid)
same_account = {u: min(ids) for ids in ids_of_name.values() if len(ids) > 1 for u in ids if u != min(ids)}   # L-10
assert all(same_account.get(u) == first for u, first in TWIN_ACCOUNTS.items()), "the twins follow the same rule (W5)"
shared_names = sum(1 for ids in ids_of_name.values() if len(ids) > 1)
del ids_of_name
user_key = {}
profiled = 0
for r in read_rows("users_clean.csv"):
    uid = to_int(r["user_id"])
    if uid in user_key:
        counts["users: repeated user_id skipped"] += 1
        continue
    user_key[uid] = len(user_key) + 1
    month = r.get("created_month", "").strip()
    profiled += to_flag(r.get("is_profiled"))
    w.write([user_key[uid], uid, r.get("username") or None, to_int(r.get("follower_count")),
             to_int(r.get("following_count")), month[:10] or None, to_flag(r.get("is_profiled")),
             to_flag(r.get("counts_unreliable")), same_account.get(uid), 0])
w.close()


def ukey(uid, what):
    """user_id -> user_key; a missing or unknown user becomes -1 (and is counted)."""
    if uid is None:
        return UNKNOWN
    k = user_key.get(uid)
    if k is None:
        counts[what + ": user not in users_clean -> -1"] += 1
        return UNKNOWN
    return k


print(f"users: {len(user_key):,} + unknown | profiled {profiled:,}, stubs {len(user_key) - profiled:,}")
print("twin accounts found:", {u: TWIN_ACCOUNTS[u] for u in TWIN_ACCOUNTS if u in user_key})
print(f"usernames under several ids: {shared_names:,} | ids linked by same_account_as: {len(same_account):,} (L-10)")

post_category = {}
for r in read_rows("post_categories.csv"):
    post_category[to_int(r["post_id"])] = (to_int(r["category_id"]), r.get("category_source") or None,
                                           r.get("confidence") or None, to_float(r.get("model_probability")))

quoted = {}                                      # quoting post -> quoted post
if (CLEANED / "quotes_clean.csv").exists():
    for r in read_rows("quotes_clean.csv"):
        qp, qd = to_int(r.get("quoting_post_id")), to_int(r.get("quoted_post_id"))
        if qp is not None and qd is not None and qp not in quoted:
            quoted[qp] = qd

dominant = set()                                 # posts flagged in Assignment 1
for r in read_rows("events_clean.csv"):
    if to_flag(r.get("dominant_post")):
        dominant.add(to_int(r["post_id"]))

old_to_kept = {}                                 # merged post ids (Assignment 1)
for r in read_rows("post_id_map.csv"):
    old_to_kept[to_int(r["old_id"])] = to_int(r["kept_id"])

post_files = [("posts_clean.csv", "truths"), ("posts_arff_clean.csv", "arff")]
author_of, counters_of, created_of, is_retruth_post, media_known = {}, {}, {}, set(), set()
for name, source in post_files:                  # first pass over the posts
    for r in read_rows(name):
        pid = to_int(r["post_id"])
        author_of[pid] = to_int(r.get("author_id"))
        counters_of[pid] = tuple(to_int(r.get(c)) for c in ("like_count", "retruth_count", "reply_count"))
        created_of[pid] = parse_time(r.get("created_at_utc"))
        if to_flag(r.get("is_retruth")):
            is_retruth_post.add(pid)
        if (r.get("source") or source).strip() == "truths" and to_int(r.get("scrape_year")) == 2022:
            media_known.add(pid)                 # media data exist for the 2022 posts only (W8)


def kept(pid):
    """A post id of the cleaned files -> the post it is (merged ids follow post_id_map); None if unknown."""
    if pid in author_of:
        return pid
    k = old_to_kept.get(pid)
    return k if k in author_of else None


print(f"posts with a category: {len(post_category):,} | posts that quote another: {len(quoted):,}")
print("dominant posts:", sorted(dominant))
print(f"merged post ids: {len(old_to_kept):,} | posts (first pass): {len(author_of):,}, retruths {len(is_retruth_post):,}, "
      f"with media data (2022 truths): {len(media_known):,}")

file_kb = {}                                     # media file -> estimated size
for r in read_rows("media_items.csv"):
    ftype = (r.get("media_type") or "").upper()
    if ftype in SIZE_KB:
        file_kb[to_int(r["media_id"])] = SIZE_KB[ftype]
    else:
        counts["media: file of unknown type left out"] += 1

files_of = defaultdict(set)                      # post -> its files
for r in read_rows("post_media.csv"):
    p, m = kept(to_int(r["post_id"])), to_int(r["media_id"])
    if p is None or m not in file_kb:
        counts["media: link to a missing post or file left out"] += 1
    else:
        files_of[p].add(m)

first_post = {}                                  # file -> the first post that uses it
for p, ms in files_of.items():
    rank = (created_of[p] or datetime.max, p)
    for m in ms:
        if m not in first_post or rank < first_post[m][0]:
            first_post[m] = (rank, p)
first_post = {m: p for m, (_, p) in first_post.items()}

media_of = {}                                    # post -> (count, kb every use, kb first use); 2022 truths only
for p in media_known:
    ms = files_of.get(p, ())
    media_of[p] = (len(ms), sum(file_kb[m] for m in ms), sum(file_kb[m] for m in ms if first_post[m] == p))
outside = sum(1 for p in files_of if p not in media_known)
counts["media: posts with files outside the 2022 truths posts (media left empty)"] += outside


def norm_tag(tag):
    return (tag or "").strip().lstrip("#").strip().lower()


tags_of = defaultdict(set)                       # post -> its distinct hashtags
for r in read_rows("text_hashtags.csv"):
    p, t = kept(to_int(r["post_id"])), norm_tag(r.get("hashtag_key"))
    if p is not None and t:
        tags_of[p].add(t)
item_tag = {to_int(r["hashtag_key_id"]): norm_tag(r.get("hashtag_key")) for r in read_rows("hashtag_items.csv")}
for r in read_rows("post_hashtags.csv"):
    p, t = kept(to_int(r["post_id"])), item_tag.get(to_int(r["hashtag_key_id"]))
    if p is not None and t:
        tags_of[p].add(t)
hashtag_count = {p: len(ts) for p, ts in tags_of.items()}
del tags_of, item_tag, files_of

with_media = sum(1 for c, _, _ in media_of.values() if c)
print(f"media files with a known type: {len(file_kb):,} | files used by a post: {len(first_post):,}")
print(f"2022 truths posts: {len(media_of):,}, with media {with_media:,} | links counted: "
      f"{sum(c for c, _, _ in media_of.values()):,}")
print(f"storage, every use: {sum(k for _, k, _ in media_of.values()) / 1024 ** 2:,.1f} GB | "
      f"each file once: {sum(f for _, _, f in media_of.values()) / 1024 ** 2:,.1f} GB")
print(f"posts with a hashtag: {len(hashtag_count):,} | post-hashtag pairs: {sum(hashtag_count.values()):,}")

w = Writer("dim_post", [
    "post_key", "post_id", "external_id", "post_source", "scrape_year", "post_kind", "author_user_key",
    "category_key", "category_source", "category_confidence", "model_probability", "created_at",
    "created_date_key", "created_time_key", "original_post_id", "original_author_user_key",
    "reposts_trump", "quoted_post_id", "like_count", "retruth_count", "reply_count",
    "media_count", "media_kb", "media_kb_first_use", "hashtag_count", "has_copied_counters", "dominant_post"])
w.write([UNKNOWN, UNKNOWN, None, "unknown", None, "unknown", UNKNOWN, UNKNOWN, None, None, None, None,
         UNKNOWN, UNKNOWN, None, None, 0, None, None, None, None, None, None, None, 0, 0, 0])
post_key = {}
post_info = {UNKNOWN: (UNKNOWN, UNKNOWN, (0, 0, 0), 0)}   # post_key -> (author, category, media, media known) for the facts
seen_kinds = Counter()
for name, source in post_files:
    for r in read_rows(name):
        pid = to_int(r["post_id"])
        if pid in post_key:
            counts["posts: repeated post_id skipped"] += 1
            continue
        post_key[pid] = len(post_key) + 1
        source = (r.get("source") or source).strip() or source
        year = to_int(r.get("scrape_year"))
        retruth, reply = to_flag(r.get("is_retruth")), to_flag(r.get("is_reply"))
        kind = "retruth" if retruth else "reply" if reply else "ordinary"   # as in Assignment 2
        created = created_of[pid]
        if created is None:
            counts["posts: no creation time -> date and hour -1"] += 1
            dkey = tkey = UNKNOWN
        else:
            et = to_eastern(created)             # keys in US Eastern time; created_at stays UTC (L-07)
            dates.add(et.date()); dkey, tkey = date_key(et), et.hour
        orig = to_int(r.get("original_post_id")) if retruth else None
        orig_author = author_of.get(orig) if orig is not None else None   # None: original not in our files
        copied = int(retruth == 1 and any(c for c in counters_of[pid]))
        trump = int(retruth == 1 and orig_author == TRUMP_USER_ID and orig not in is_retruth_post)
        cat = post_category.get(pid)
        if cat is None:
            counts["posts: no category -> -1"] += 1
            cat = (UNKNOWN, None, None, None)
        media = media_of.get(pid)                # None: unknown (2024, ARFF)
        akey, ckey = ukey(author_of[pid], "posts (author)"), category_key.get(cat[0], UNKNOWN)
        w.write([post_key[pid], pid, r.get("external_id") or None, source, year, kind, akey, ckey, cat[1], cat[2],
                 None if cat[3] is None else "%.3f" % cat[3], fmt_time(created), dkey, tkey, orig,
                 None if orig_author is None else ukey(orig_author, "posts (original author)"),
                 trump, quoted.get(pid),
                 to_int(r.get("like_count")), to_int(r.get("retruth_count")), to_int(r.get("reply_count")),
                 *(media if media else (None, None, None)), hashtag_count.get(pid, 0), copied, int(pid in dominant)])
        post_info[post_key[pid]] = (akey, ckey, media or (0, 0, 0), int(media is not None))
        seen_kinds[(source, kind)] += 1
        counts["posts: retruths of Trump's own posts (reposts_trump)"] += trump
        counts["posts: retruths with copied counters (any counter > 0)"] += copied
        counts["posts: media_count > 0"] += bool(media and media[0])
        counts["posts: media unknown (2024, ARFF)"] += media is None
w.close()
del counters_of, is_retruth_post, created_of, media_of, hashtag_count

print(f"posts: {len(post_key):,} + unknown")
print("by source and kind:", dict(seen_kinds))
for k in ("posts: retruths of Trump's own posts (reposts_trump)", "posts: retruths with copied counters (any counter > 0)",
          "posts: media_count > 0", "posts: media unknown (2024, ARFF)"):
    print(f"  {k}: {counts[k]:,}")

w = Writer("fact_events", [
    "event_key", "event_id", "event_type_key", "post_key", "actor_user_key", "author_user_key", "category_key",
    "date_key", "time_key", "flags_key", "event_time", "is_repeat", "date_usable", "time_of_day_usable",
    "time_from_post", "dominant_post", "post_created", "media_known", "media_count", "media_kb", "media_kb_first_use"])
by_type, flags = Counter(), Counter()
for r in read_rows("events_clean.csv"):
    code = r["event_type"].strip()
    if code not in event_type_key:
        counts["events: unknown event type skipped"] += 1
        continue
    pid = kept(to_int(r["post_id"]))
    pk = post_key.get(pid, UNKNOWN)
    if pk == UNKNOWN:
        counts["events: post not found -> -1"] += 1
    akey, ckey, media, mknown = post_info[pk]
    actor = UNKNOWN if to_flag(r.get("user_unknown")) else ukey(to_int(r.get("user_id")), "events (actor)")
    t = parse_time(r.get("event_time"))          # UTC: creations from the post id, other events as given
    date_ok, time_ok = to_flag(r.get("date_usable")), to_flag(r.get("time_of_day_usable"))
    if t is None or not date_ok:                 # placeholder or missing time: unknown date and hour (L-01)
        dkey, tkey = UNKNOWN, UNKNOWN
        counts["events: no time -> date and hour -1"] += t is None
    else:
        et = to_eastern(t)                       # keys in US Eastern time (L-07)
        dates.add(et.date())
        dkey, tkey = date_key(et), (et.hour if time_ok else UNKNOWN)
    repeat, dom = to_flag(r.get("is_repeat")), to_flag(r.get("dominant_post"))
    created = int(code == "CR" and not repeat)
    from_post = to_flag(r.get("time_from_post"))
    eid = to_int(r["event_id"])
    w.write([eid, eid, event_type_key[code], pk, actor, akey, ckey, dkey, tkey,
             repeat + 2 * dom + 4 * created + 8 * mknown,          # flags_key (L-09)
             fmt_time(t), repeat, date_ok, time_ok, from_post, dom, created, mknown,
             *(media if created else (0, 0, 0))])
    by_type[code] += 1
    for name, v in [("unknown actor", actor == UNKNOWN), ("is_repeat", repeat), ("date unknown (-1)", dkey == UNKNOWN),
                    ("hour unknown (-1)", tkey == UNKNOWN), ("time from post", from_post), ("dominant post", dom),
                    ("post_created", created), ("media known", mknown)]:
        flags[name] += v
    flags["media_kb on post_created rows"] += media[1] if created else 0
w.close()
del post_info

n = tables["fact_events"].rows
print(f"events: {n:,} | by type: {dict(by_type)}")
print("flags:", {k: f"{v:,} ({v / n:.1%})" for k, v in flags.items() if k != "media_kb on post_created rows"})
print(f"media on the post_created rows: {flags['media_kb on post_created rows'] / 1024 ** 2:,.1f} GB (every use)")

w = Writer("dim_date", ["date_key", "full_date", "day", "day_of_week", "day_name", "month", "month_name",
                        "month_key", "quarter", "quarter_key", "year", "season", "season_year", "season_key"])
w.write([UNKNOWN, "1900-01-01", 0, 0, "Unknown", 0, "Unknown", UNKNOWN, 0, UNKNOWN, UNKNOWN, "Unknown", UNKNOWN, UNKNOWN])
d, last = min(dates), max(dates)                 # US Eastern days (L-07)
while d <= last:
    season, season_year = season_of(d)
    quarter = (d.month - 1) // 3 + 1
    w.write([date_key(d), d.isoformat(), d.day, d.isoweekday(), DAY_NAMES[d.weekday()], d.month,
             MONTH_NAMES[d.month - 1], d.year * 100 + d.month, quarter, d.year * 10 + quarter, d.year, season,
             season_year, season_year * 10 + SEASON_NUMBER[season]])   # quarter_key YYYYQ, season_key (L-08)
    d += timedelta(days=1)
w.close()
print(f"dates: {min(dates)} to {last}: {tables['dim_date'].rows - 1:,} days + unknown | days used: {len(dates):,}")
print("example: 2023-12-15 ->", season_of(date(2023, 12, 15)), "| 2024-02-10 ->", season_of(date(2024, 2, 10)))

FOREIGN_KEYS = [  # table, column, referenced table, its key
    ("dim_post", "author_user_key", "dim_user", "user_key"),
    ("dim_post", "original_author_user_key", "dim_user", "user_key"),
    ("dim_post", "category_key", "dim_category", "category_key"),
    ("dim_post", "created_date_key", "dim_date", "date_key"),
    ("dim_post", "created_time_key", "dim_time", "time_key"),
    ("fact_events", "event_type_key", "dim_event_type", "event_type_key"),
    ("fact_events", "post_key", "dim_post", "post_key"),
    ("fact_events", "actor_user_key", "dim_user", "user_key"),
    ("fact_events", "author_user_key", "dim_user", "user_key"),
    ("fact_events", "category_key", "dim_category", "category_key"),
    ("fact_events", "date_key", "dim_date", "date_key"),
    ("fact_events", "time_key", "dim_time", "time_key"),
    ("fact_events", "flags_key", "dim_flags", "flags_key"),
]
UNIQUE = [("dim_post", "post_id"), ("dim_user", "user_id"), ("dim_date", "full_date"),
          ("dim_event_type", "event_type_code"), ("dim_flags", "flags_key"), ("fact_events", "event_key"),
          ("fact_events", "event_id")]

print("Rows written (the first row of each dimension is the unknown member -1, where it has one):")
for t in tables.values():
    print("  %-22s %12s" % (t.name + ".csv", format(t.rows, ",")))
print("\nNotes:")
for k in sorted(counts):
    print("  %-62s %10s" % (k, format(counts[k], ",")))

ok = True
for t in tables.values():                        # read-back: rows and fields per row
    n, width = 0, len(t.header)
    with open(t.path, newline="", encoding="utf-8") as f:
        reader = csv.reader(f)
        header = next(reader)
        for row in reader:
            n += 1
            if len(row) != width:
                print("  !! %s row %d has %d fields, expected %d" % (t.name, n, len(row), width)); ok = False
    if n != t.rows or header != t.header:
        print("  !! %s: read back %d rows, wrote %d" % (t.name, n, t.rows)); ok = False
keys = {}
for table, col, ref, refcol in FOREIGN_KEYS:     # every foreign key in its dimension
    if ref not in keys:
        keys[ref] = {r[refcol] for r in read_rows(ref + ".csv", OUT)}
    bad = sum(1 for r in read_rows(table + ".csv", OUT) if r[col] != "" and r[col] not in keys[ref])
    if bad:
        print("  !! %s.%s: %d values not in %s" % (table, col, bad, ref)); ok = False
del keys
for table, col in UNIQUE:                        # natural keys unique
    seen, dup = set(), 0
    for r in read_rows(table + ".csv", OUT):
        v = r[col]
        if v == "":
            continue
        dup += v in seen; seen.add(v)
    if dup:
        print("  !! %s.%s: %d repeated values" % (table, col, dup)); ok = False
bad = sum(1 for r in read_rows("fact_events.csv", OUT)    # the rule the schema's check constraint enforces
          if int(r["flags_key"]) != int(r["is_repeat"]) + 2 * int(r["dominant_post"])
          + 4 * int(r["post_created"]) + 8 * int(r["media_known"]))
if bad:
    print("  !! fact_events.flags_key: %d rows do not match their flags" % bad); ok = False
post_when = {r["post_key"]: (r["created_date_key"], r["created_time_key"]) for r in read_rows("dim_post.csv", OUT)}
bad = sum(1 for r in read_rows("fact_events.csv", OUT)  # a creation carries its post's US Eastern date and hour
          if r["event_type_key"] == str(event_type_key["CR"]) and (r["date_key"], r["time_key"]) != post_when[r["post_key"]])
if bad:
    print("  !! fact_events: %d creation events do not carry their post's date and hour" % bad); ok = False
del post_when
print("\nChecks (read-back, fields per row, foreign keys, unique keys, flags, creation times):", "all passed" if ok else "SOME FAILED (see above)")
print("Done in %.0f s." % (time.time() - START))
