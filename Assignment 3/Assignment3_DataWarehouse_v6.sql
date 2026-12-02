-- =====================================================================
-- Assignment 3 · Truth Social events data warehouse (Group 21) · v6, 28 Nov 2026
-- v6 (after the team's review of Assignments 1-7; every change is in DECISION_LOG.md):
--     FACT_EVENTS: media_known (L-02: 1 when the post has media data; the media measures stay 0,
--               never NULL) and flags_key (L-09) to the new junk dimension DIM_FLAGS;
--               date_key and time_key are US Eastern time (L-07); placeholder dates and hours
--               point to the unknown members -1 (L-01).
--     DIM_FLAGS: new (L-09), the 16 combinations of is_repeat, dominant_post, post_created,
--               media_known, with readable labels; flags_key = is_repeat + 2*dominant_post
--               + 4*post_created + 8*media_known (checked by a constraint in both tables).
--     DIM_DATE: quarter_key (YYYYQ) and season_key (season_year*10 + 1 winter .. 4 autumn) (L-08).
--     DIM_TIME: part_of_day nested in day_night (L-03): no new column, new values from Assignment 4.
--     DIM_POST: created_date_key and created_time_key in US Eastern time; created_at stays UTC (L-07).
--     DIM_USER: same_account_as also links ids that share a username (L-10): no new column.
-- v5 (25 Nov, W16): no bridge tables; media and hashtags as indicators on the post; category_key,
--     post_created and the post's media numbers on the fact.
-- v4: FACT_EVENTS.event_id NOT NULL and unique. v3: columns fitted to the cleaned files.
-- Star schema, created twice: tables ending in _python (filled by Python, Assignment 5) and
-- _IS (filled by SSIS, Assignment 7). Same columns in both. 16 tables, 13 foreign keys per copy.
-- Grain of the fact table: one event (creation, like, retruth, reply) on a post.
-- Unknown members use key -1 (written by the CSVs of Assignment 4), so every foreign key
-- is NOT NULL. Date and hour keys are US Eastern time (America/New_York); event_time and
-- created_at are UTC, for tracing (DECISIONS.md D2).
-- Re-runnable: drops every table of v1-v6 (also the old bridges and dimensions, in both
-- dbo and Group_ID_21) and creates the 16 tables again, EMPTY: reload with Assignments 5 and 7.
-- Guard (added 1 Dec, after an accidental re-run emptied the loaded warehouse): the script stops
-- before dropping anything if any table of schema Group_ID_21 holds rows. To rebuild on purpose,
-- empty the tables first (Assignment 5 section 5.3 and the first task of Load_Dimensions.dtsx).
-- =====================================================================
USE Group_ID_21_DB;
GO

-- 0. Guard: stop if the warehouse holds data (no table is named directly, so it also runs before the first build)
IF EXISTS (SELECT 1
           FROM sys.tables t
           JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
           WHERE t.schema_id = SCHEMA_ID('Group_ID_21') AND p.rows > 0)
BEGIN
    RAISERROR('Stopped, nothing was dropped: the warehouse tables hold data. This script recreates them EMPTY. To rebuild on purpose, empty the tables first, then run it again.', 16, 1);
    SET NOEXEC ON;   -- every batch below is compiled but not run, until SET NOEXEC OFF at the end
END
GO

-- 1. Drop all versions (facts and bridges first, then dimensions)
DROP TABLE IF EXISTS [dbo].FACT_EVENTS_python;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_HASHTAG_python;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_MEDIA_python;
DROP TABLE IF EXISTS [dbo].DIM_POST_python;
DROP TABLE IF EXISTS [dbo].DIM_HASHTAG_python;
DROP TABLE IF EXISTS [dbo].DIM_MEDIA_python;
DROP TABLE IF EXISTS [dbo].DIM_FLAGS_python;
DROP TABLE IF EXISTS [dbo].DIM_EVENT_TYPE_python;
DROP TABLE IF EXISTS [dbo].DIM_CATEGORY_python;
DROP TABLE IF EXISTS [dbo].DIM_USER_python;
DROP TABLE IF EXISTS [dbo].DIM_TIME_python;
DROP TABLE IF EXISTS [dbo].DIM_DATE_python;
DROP TABLE IF EXISTS [dbo].FACT_EVENTS_IS;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_HASHTAG_IS;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_MEDIA_IS;
DROP TABLE IF EXISTS [dbo].DIM_POST_IS;
DROP TABLE IF EXISTS [dbo].DIM_HASHTAG_IS;
DROP TABLE IF EXISTS [dbo].DIM_MEDIA_IS;
DROP TABLE IF EXISTS [dbo].DIM_FLAGS_IS;
DROP TABLE IF EXISTS [dbo].DIM_EVENT_TYPE_IS;
DROP TABLE IF EXISTS [dbo].DIM_CATEGORY_IS;
DROP TABLE IF EXISTS [dbo].DIM_USER_IS;
DROP TABLE IF EXISTS [dbo].DIM_TIME_IS;
DROP TABLE IF EXISTS [dbo].DIM_DATE_IS;
DROP TABLE IF EXISTS [Group_ID_21].FACT_EVENTS_python;
DROP TABLE IF EXISTS [Group_ID_21].BRIDGE_POST_HASHTAG_python;
DROP TABLE IF EXISTS [Group_ID_21].BRIDGE_POST_MEDIA_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_POST_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_HASHTAG_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_MEDIA_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_FLAGS_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_EVENT_TYPE_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_CATEGORY_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_USER_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_TIME_python;
DROP TABLE IF EXISTS [Group_ID_21].DIM_DATE_python;
DROP TABLE IF EXISTS [Group_ID_21].FACT_EVENTS_IS;
DROP TABLE IF EXISTS [Group_ID_21].BRIDGE_POST_HASHTAG_IS;
DROP TABLE IF EXISTS [Group_ID_21].BRIDGE_POST_MEDIA_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_POST_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_HASHTAG_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_MEDIA_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_FLAGS_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_EVENT_TYPE_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_CATEGORY_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_USER_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_TIME_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_DATE_IS;
GO

-- =====================================================================
-- Tables ending in _python
-- =====================================================================
CREATE TABLE [Group_ID_21].DIM_DATE_python (
    date_key     INT NOT NULL,             -- YYYYMMDD, a US Eastern calendar day (L-07); -1 = unknown
    full_date    DATE NOT NULL,
    day          TINYINT NOT NULL,
    day_of_week  TINYINT NOT NULL,
    day_name     NVARCHAR(10) NOT NULL,
    month        TINYINT NOT NULL,
    month_name   NVARCHAR(10) NOT NULL,
    month_key    INT NOT NULL,             -- YYYYMM
    quarter      TINYINT NOT NULL,
    quarter_key  INT NOT NULL,             -- v6: YYYYQ (L-08)
    year         SMALLINT NOT NULL,
    season       NVARCHAR(10) NOT NULL,
    season_year  SMALLINT NOT NULL,        -- December counts with the following winter (W10)
    season_key   INT NOT NULL,             -- v6: season_year*10 + 1 winter, 2 spring, 3 summer, 4 autumn (L-08)
    CONSTRAINT PK_DIM_DATE_python PRIMARY KEY (date_key),
    CONSTRAINT UQ_DIM_DATE_python_full_date UNIQUE (full_date)
);
GO

CREATE TABLE [Group_ID_21].DIM_TIME_python (
    time_key     INT NOT NULL,             -- hour 0-23 in US Eastern time (L-07); -1 = unknown
    hour         SMALLINT NOT NULL,
    hour_label   NVARCHAR(7) NOT NULL,
    day_night    NVARCHAR(7) NOT NULL,     -- Night 20:00-07:59, Day 08:00-19:59 (W10)
    part_of_day  NVARCHAR(10) NOT NULL,    -- v6: Morning 08-11, Afternoon 12-15, Evening 16-19, Night 20-07 (L-03)
    CONSTRAINT PK_DIM_TIME_python PRIMARY KEY (time_key)
);
GO

CREATE TABLE [Group_ID_21].DIM_USER_python (
    user_key           INT NOT NULL,
    user_id            BIGINT NULL,
    username           NVARCHAR(100) NULL,
    follower_count     BIGINT NULL,
    following_count    BIGINT NULL,
    created_month      DATE NULL,
    is_profiled        BIT NOT NULL,
    counts_unreliable  BIT NOT NULL,
    same_account_as    BIGINT NULL,        -- the account's lowest user_id: twins (W5) and, since v6, shared usernames (L-10)
    is_unknown         BIT NOT NULL,
    CONSTRAINT PK_DIM_USER_python PRIMARY KEY (user_key),
    CONSTRAINT UQ_DIM_USER_python_user_id UNIQUE (user_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_CATEGORY_python (
    category_key   INT NOT NULL,
    category_id    INT NOT NULL,
    category_code  NVARCHAR(50) NULL,
    category_name  NVARCHAR(150) NOT NULL,
    category_kind  NVARCHAR(20) NULL,
    definition     NVARCHAR(500) NULL,
    CONSTRAINT PK_DIM_CATEGORY_python PRIMARY KEY (category_key),
    CONSTRAINT UQ_DIM_CATEGORY_python_category_id UNIQUE (category_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_EVENT_TYPE_python (
    event_type_key   INT NOT NULL,
    event_type_code  NVARCHAR(5) NOT NULL,
    event_type_name  NVARCHAR(50) NOT NULL,
    description      NVARCHAR(255) NULL,
    CONSTRAINT PK_DIM_EVENT_TYPE_python PRIMARY KEY (event_type_key),
    CONSTRAINT UQ_DIM_EVENT_TYPE_python_event_type_code UNIQUE (event_type_code)
);
GO

CREATE TABLE [Group_ID_21].DIM_FLAGS_python (            -- v6: junk dimension of the event flags (L-09), 16 rows
    flags_key       TINYINT NOT NULL,
    is_repeat       BIT NOT NULL,
    dominant_post   BIT NOT NULL,
    post_created    BIT NOT NULL,
    media_known     BIT NOT NULL,
    repeat_label    NVARCHAR(20) NOT NULL, -- 'Repeat' / 'First time'
    dominant_label  NVARCHAR(20) NOT NULL, -- 'Dominant post' / 'Other post'
    created_label   NVARCHAR(20) NOT NULL, -- 'Post creation' / 'Other event'
    media_label     NVARCHAR(20) NOT NULL, -- 'Media known' / 'Media unknown'
    CONSTRAINT PK_DIM_FLAGS_python PRIMARY KEY (flags_key),
    CONSTRAINT UQ_DIM_FLAGS_python_flags UNIQUE (is_repeat, dominant_post, post_created, media_known),
    CONSTRAINT CK_DIM_FLAGS_python_flags_key CHECK (flags_key = CAST(is_repeat AS TINYINT) + 2 * CAST(dominant_post AS TINYINT) + 4 * CAST(post_created AS TINYINT) + 8 * CAST(media_known AS TINYINT))
);
GO

CREATE TABLE [Group_ID_21].DIM_POST_python (
    post_key                  INT NOT NULL,
    post_id                   BIGINT NOT NULL,
    external_id               NVARCHAR(64) NULL,
    post_source               NVARCHAR(10) NOT NULL,
    scrape_year               SMALLINT NULL,
    post_kind                 NVARCHAR(20) NOT NULL,
    author_user_key           INT NOT NULL,
    category_key              INT NOT NULL,
    category_source           NVARCHAR(30) NULL,
    category_confidence       NVARCHAR(10) NULL,
    model_probability         DECIMAL(4,3) NULL,
    created_at                DATETIME2(3) NULL,   -- UTC, from the post id
    created_date_key          INT NOT NULL,        -- v6: US Eastern day of created_at (L-07)
    created_time_key          INT NOT NULL,        -- v6: US Eastern hour of created_at (L-07)
    original_post_id          BIGINT NULL,
    original_author_user_key  INT NULL,
    reposts_trump             BIT NOT NULL,
    quoted_post_id            BIGINT NULL,
    like_count                BIGINT NULL,
    retruth_count             BIGINT NULL,
    reply_count               BIGINT NULL,
    media_count               INT NULL,        -- files on the post (NULL = unknown: 2024 and ARFF posts)
    media_kb                  INT NULL,        -- estimated size of those files (A16, every use)
    media_kb_first_use        INT NULL,        -- sizes of the files this post is the first to use (A16, each file once)
    hashtag_count             INT NOT NULL,    -- hashtags of the post (text + 2022 link table, no duplicates)
    has_copied_counters       BIT NOT NULL,
    dominant_post             BIT NOT NULL,
    CONSTRAINT PK_DIM_POST_python PRIMARY KEY (post_key),
    CONSTRAINT UQ_DIM_POST_python_post_id UNIQUE (post_id),
    CONSTRAINT FK_DIM_POST_python_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_DIM_POST_python_original_author_user_key FOREIGN KEY (original_author_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_DIM_POST_python_category_key FOREIGN KEY (category_key) REFERENCES [Group_ID_21].DIM_CATEGORY_python(category_key),
    CONSTRAINT FK_DIM_POST_python_created_date_key FOREIGN KEY (created_date_key) REFERENCES [Group_ID_21].DIM_DATE_python(date_key),
    CONSTRAINT FK_DIM_POST_python_created_time_key FOREIGN KEY (created_time_key) REFERENCES [Group_ID_21].DIM_TIME_python(time_key)
);
GO

CREATE TABLE [Group_ID_21].FACT_EVENTS_python (
    event_key           BIGINT NOT NULL,
    event_id            BIGINT NOT NULL,
    event_type_key      INT NOT NULL,
    post_key            INT NOT NULL,
    actor_user_key      INT NOT NULL,
    author_user_key     INT NOT NULL,
    category_key        INT NOT NULL,    -- the post's category on every event
    date_key            INT NOT NULL,    -- v6: US Eastern day (L-07); -1 for placeholder dates (L-01)
    time_key            INT NOT NULL,    -- v6: US Eastern hour (L-07); -1 for placeholder times (L-01)
    flags_key           TINYINT NOT NULL,-- v6: to DIM_FLAGS (L-09)
    event_time          DATETIME2(3) NULL,  -- UTC the keys come from: creations from the post id, others as stored
    is_repeat           BIT NOT NULL,
    date_usable         BIT NOT NULL,
    time_of_day_usable  BIT NOT NULL,
    time_from_post      BIT NOT NULL,
    dominant_post       BIT NOT NULL,
    post_created        BIT NOT NULL,    -- 1 on the post's counted creation (CR and not a repeat)
    media_known         BIT NOT NULL,    -- v6: 1 when the post has media data (2022 truths posts) (L-02)
    media_count         INT NOT NULL,    -- on the post_created row, else 0 (never NULL: L-02)
    media_kb            INT NOT NULL,    -- on the post_created row, else 0
    media_kb_first_use  INT NOT NULL,    -- on the post_created row, else 0
    CONSTRAINT PK_FACT_EVENTS_python PRIMARY KEY (event_key),
    CONSTRAINT UQ_FACT_EVENTS_python_event_id UNIQUE (event_id),
    CONSTRAINT CK_FACT_EVENTS_python_flags_key CHECK (flags_key = CAST(is_repeat AS TINYINT) + 2 * CAST(dominant_post AS TINYINT) + 4 * CAST(post_created AS TINYINT) + 8 * CAST(media_known AS TINYINT)),
    CONSTRAINT FK_FACT_EVENTS_python_event_type_key FOREIGN KEY (event_type_key) REFERENCES [Group_ID_21].DIM_EVENT_TYPE_python(event_type_key),
    CONSTRAINT FK_FACT_EVENTS_python_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_python(post_key),
    CONSTRAINT FK_FACT_EVENTS_python_actor_user_key FOREIGN KEY (actor_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_FACT_EVENTS_python_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_FACT_EVENTS_python_category_key FOREIGN KEY (category_key) REFERENCES [Group_ID_21].DIM_CATEGORY_python(category_key),
    CONSTRAINT FK_FACT_EVENTS_python_date_key FOREIGN KEY (date_key) REFERENCES [Group_ID_21].DIM_DATE_python(date_key),
    CONSTRAINT FK_FACT_EVENTS_python_time_key FOREIGN KEY (time_key) REFERENCES [Group_ID_21].DIM_TIME_python(time_key),
    CONSTRAINT FK_FACT_EVENTS_python_flags_key FOREIGN KEY (flags_key) REFERENCES [Group_ID_21].DIM_FLAGS_python(flags_key)
);
GO

-- =====================================================================
-- Tables ending in _IS
-- =====================================================================
CREATE TABLE [Group_ID_21].DIM_DATE_IS (
    date_key     INT NOT NULL,             -- YYYYMMDD, a US Eastern calendar day (L-07); -1 = unknown
    full_date    DATE NOT NULL,
    day          TINYINT NOT NULL,
    day_of_week  TINYINT NOT NULL,
    day_name     NVARCHAR(10) NOT NULL,
    month        TINYINT NOT NULL,
    month_name   NVARCHAR(10) NOT NULL,
    month_key    INT NOT NULL,             -- YYYYMM
    quarter      TINYINT NOT NULL,
    quarter_key  INT NOT NULL,             -- v6: YYYYQ (L-08)
    year         SMALLINT NOT NULL,
    season       NVARCHAR(10) NOT NULL,
    season_year  SMALLINT NOT NULL,        -- December counts with the following winter (W10)
    season_key   INT NOT NULL,             -- v6: season_year*10 + 1 winter, 2 spring, 3 summer, 4 autumn (L-08)
    CONSTRAINT PK_DIM_DATE_IS PRIMARY KEY (date_key),
    CONSTRAINT UQ_DIM_DATE_IS_full_date UNIQUE (full_date)
);
GO

CREATE TABLE [Group_ID_21].DIM_TIME_IS (
    time_key     INT NOT NULL,             -- hour 0-23 in US Eastern time (L-07); -1 = unknown
    hour         SMALLINT NOT NULL,
    hour_label   NVARCHAR(7) NOT NULL,
    day_night    NVARCHAR(7) NOT NULL,     -- Night 20:00-07:59, Day 08:00-19:59 (W10)
    part_of_day  NVARCHAR(10) NOT NULL,    -- v6: Morning 08-11, Afternoon 12-15, Evening 16-19, Night 20-07 (L-03)
    CONSTRAINT PK_DIM_TIME_IS PRIMARY KEY (time_key)
);
GO

CREATE TABLE [Group_ID_21].DIM_USER_IS (
    user_key           INT NOT NULL,
    user_id            BIGINT NULL,
    username           NVARCHAR(100) NULL,
    follower_count     BIGINT NULL,
    following_count    BIGINT NULL,
    created_month      DATE NULL,
    is_profiled        BIT NOT NULL,
    counts_unreliable  BIT NOT NULL,
    same_account_as    BIGINT NULL,        -- the account's lowest user_id: twins (W5) and, since v6, shared usernames (L-10)
    is_unknown         BIT NOT NULL,
    CONSTRAINT PK_DIM_USER_IS PRIMARY KEY (user_key),
    CONSTRAINT UQ_DIM_USER_IS_user_id UNIQUE (user_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_CATEGORY_IS (
    category_key   INT NOT NULL,
    category_id    INT NOT NULL,
    category_code  NVARCHAR(50) NULL,
    category_name  NVARCHAR(150) NOT NULL,
    category_kind  NVARCHAR(20) NULL,
    definition     NVARCHAR(500) NULL,
    CONSTRAINT PK_DIM_CATEGORY_IS PRIMARY KEY (category_key),
    CONSTRAINT UQ_DIM_CATEGORY_IS_category_id UNIQUE (category_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_EVENT_TYPE_IS (
    event_type_key   INT NOT NULL,
    event_type_code  NVARCHAR(5) NOT NULL,
    event_type_name  NVARCHAR(50) NOT NULL,
    description      NVARCHAR(255) NULL,
    CONSTRAINT PK_DIM_EVENT_TYPE_IS PRIMARY KEY (event_type_key),
    CONSTRAINT UQ_DIM_EVENT_TYPE_IS_event_type_code UNIQUE (event_type_code)
);
GO

CREATE TABLE [Group_ID_21].DIM_FLAGS_IS (            -- v6: junk dimension of the event flags (L-09), 16 rows
    flags_key       TINYINT NOT NULL,
    is_repeat       BIT NOT NULL,
    dominant_post   BIT NOT NULL,
    post_created    BIT NOT NULL,
    media_known     BIT NOT NULL,
    repeat_label    NVARCHAR(20) NOT NULL, -- 'Repeat' / 'First time'
    dominant_label  NVARCHAR(20) NOT NULL, -- 'Dominant post' / 'Other post'
    created_label   NVARCHAR(20) NOT NULL, -- 'Post creation' / 'Other event'
    media_label     NVARCHAR(20) NOT NULL, -- 'Media known' / 'Media unknown'
    CONSTRAINT PK_DIM_FLAGS_IS PRIMARY KEY (flags_key),
    CONSTRAINT UQ_DIM_FLAGS_IS_flags UNIQUE (is_repeat, dominant_post, post_created, media_known),
    CONSTRAINT CK_DIM_FLAGS_IS_flags_key CHECK (flags_key = CAST(is_repeat AS TINYINT) + 2 * CAST(dominant_post AS TINYINT) + 4 * CAST(post_created AS TINYINT) + 8 * CAST(media_known AS TINYINT))
);
GO

CREATE TABLE [Group_ID_21].DIM_POST_IS (
    post_key                  INT NOT NULL,
    post_id                   BIGINT NOT NULL,
    external_id               NVARCHAR(64) NULL,
    post_source               NVARCHAR(10) NOT NULL,
    scrape_year               SMALLINT NULL,
    post_kind                 NVARCHAR(20) NOT NULL,
    author_user_key           INT NOT NULL,
    category_key              INT NOT NULL,
    category_source           NVARCHAR(30) NULL,
    category_confidence       NVARCHAR(10) NULL,
    model_probability         DECIMAL(4,3) NULL,
    created_at                DATETIME2(3) NULL,   -- UTC, from the post id
    created_date_key          INT NOT NULL,        -- v6: US Eastern day of created_at (L-07)
    created_time_key          INT NOT NULL,        -- v6: US Eastern hour of created_at (L-07)
    original_post_id          BIGINT NULL,
    original_author_user_key  INT NULL,
    reposts_trump             BIT NOT NULL,
    quoted_post_id            BIGINT NULL,
    like_count                BIGINT NULL,
    retruth_count             BIGINT NULL,
    reply_count               BIGINT NULL,
    media_count               INT NULL,        -- files on the post (NULL = unknown: 2024 and ARFF posts)
    media_kb                  INT NULL,        -- estimated size of those files (A16, every use)
    media_kb_first_use        INT NULL,        -- sizes of the files this post is the first to use (A16, each file once)
    hashtag_count             INT NOT NULL,    -- hashtags of the post (text + 2022 link table, no duplicates)
    has_copied_counters       BIT NOT NULL,
    dominant_post             BIT NOT NULL,
    CONSTRAINT PK_DIM_POST_IS PRIMARY KEY (post_key),
    CONSTRAINT UQ_DIM_POST_IS_post_id UNIQUE (post_id),
    CONSTRAINT FK_DIM_POST_IS_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_DIM_POST_IS_original_author_user_key FOREIGN KEY (original_author_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_DIM_POST_IS_category_key FOREIGN KEY (category_key) REFERENCES [Group_ID_21].DIM_CATEGORY_IS(category_key),
    CONSTRAINT FK_DIM_POST_IS_created_date_key FOREIGN KEY (created_date_key) REFERENCES [Group_ID_21].DIM_DATE_IS(date_key),
    CONSTRAINT FK_DIM_POST_IS_created_time_key FOREIGN KEY (created_time_key) REFERENCES [Group_ID_21].DIM_TIME_IS(time_key)
);
GO

CREATE TABLE [Group_ID_21].FACT_EVENTS_IS (
    event_key           BIGINT NOT NULL,
    event_id            BIGINT NOT NULL,
    event_type_key      INT NOT NULL,
    post_key            INT NOT NULL,
    actor_user_key      INT NOT NULL,
    author_user_key     INT NOT NULL,
    category_key        INT NOT NULL,    -- the post's category on every event
    date_key            INT NOT NULL,    -- v6: US Eastern day (L-07); -1 for placeholder dates (L-01)
    time_key            INT NOT NULL,    -- v6: US Eastern hour (L-07); -1 for placeholder times (L-01)
    flags_key           TINYINT NOT NULL,-- v6: to DIM_FLAGS (L-09)
    event_time          DATETIME2(3) NULL,  -- UTC the keys come from: creations from the post id, others as stored
    is_repeat           BIT NOT NULL,
    date_usable         BIT NOT NULL,
    time_of_day_usable  BIT NOT NULL,
    time_from_post      BIT NOT NULL,
    dominant_post       BIT NOT NULL,
    post_created        BIT NOT NULL,    -- 1 on the post's counted creation (CR and not a repeat)
    media_known         BIT NOT NULL,    -- v6: 1 when the post has media data (2022 truths posts) (L-02)
    media_count         INT NOT NULL,    -- on the post_created row, else 0 (never NULL: L-02)
    media_kb            INT NOT NULL,    -- on the post_created row, else 0
    media_kb_first_use  INT NOT NULL,    -- on the post_created row, else 0
    CONSTRAINT PK_FACT_EVENTS_IS PRIMARY KEY (event_key),
    CONSTRAINT UQ_FACT_EVENTS_IS_event_id UNIQUE (event_id),
    CONSTRAINT CK_FACT_EVENTS_IS_flags_key CHECK (flags_key = CAST(is_repeat AS TINYINT) + 2 * CAST(dominant_post AS TINYINT) + 4 * CAST(post_created AS TINYINT) + 8 * CAST(media_known AS TINYINT)),
    CONSTRAINT FK_FACT_EVENTS_IS_event_type_key FOREIGN KEY (event_type_key) REFERENCES [Group_ID_21].DIM_EVENT_TYPE_IS(event_type_key),
    CONSTRAINT FK_FACT_EVENTS_IS_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_IS(post_key),
    CONSTRAINT FK_FACT_EVENTS_IS_actor_user_key FOREIGN KEY (actor_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_FACT_EVENTS_IS_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_FACT_EVENTS_IS_category_key FOREIGN KEY (category_key) REFERENCES [Group_ID_21].DIM_CATEGORY_IS(category_key),
    CONSTRAINT FK_FACT_EVENTS_IS_date_key FOREIGN KEY (date_key) REFERENCES [Group_ID_21].DIM_DATE_IS(date_key),
    CONSTRAINT FK_FACT_EVENTS_IS_time_key FOREIGN KEY (time_key) REFERENCES [Group_ID_21].DIM_TIME_IS(time_key),
    CONSTRAINT FK_FACT_EVENTS_IS_flags_key FOREIGN KEY (flags_key) REFERENCES [Group_ID_21].DIM_FLAGS_IS(flags_key)
);
GO

-- =====================================================================
-- Check: 16 tables in schema Group_ID_21, none left in dbo; 26 foreign keys; 4 check constraints
-- =====================================================================
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
  AND (TABLE_NAME LIKE 'DIM[_]%' OR TABLE_NAME LIKE 'BRIDGE[_]%' OR TABLE_NAME LIKE 'FACT[_]%')
ORDER BY TABLE_SCHEMA, TABLE_NAME;

SELECT (SELECT COUNT(*) FROM sys.foreign_keys  WHERE schema_id = SCHEMA_ID('Group_ID_21')) AS foreign_keys,   -- expect 26
       (SELECT COUNT(*) FROM sys.check_constraints WHERE schema_id = SCHEMA_ID('Group_ID_21')) AS check_constraints; -- expect 4
GO

-- end of the guard of section 0: back to normal execution
SET NOEXEC OFF;
GO
