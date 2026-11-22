-- =====================================================================
-- Assignment 3 · Truth Social events data warehouse (Group 21) · v4, 17 Nov 2026
-- v4: FACT_EVENTS.event_id NOT NULL and unique; DIM_POST.has_media may be NULL (unknown).
-- v3: user and media columns matched to users_clean.csv and media_items.csv; sizes fitted.
-- Star schema, created twice: tables ending in _python (filled by Python,
-- Assignment 5) and _IS (filled by SSIS, Assignment 7). Same columns in both.
-- Grain of the fact table: one event (creation, like, retruth, reply) on a post.
-- Unknown members use key -1 (written by the CSVs of Assignment 4), so every
-- foreign key is NOT NULL. All times are UTC (team decision 2).
-- Re-runnable: drops the tables (in both dbo and Group_ID_21, where the first
-- version put them) and creates them again. Run only while the tables are empty.
-- =====================================================================
USE Group_ID_21_DB;
GO

-- 1. Drop old versions (facts and bridges first, then dimensions)
DROP TABLE IF EXISTS [dbo].FACT_EVENTS_python;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_HASHTAG_python;
DROP TABLE IF EXISTS [dbo].BRIDGE_POST_MEDIA_python;
DROP TABLE IF EXISTS [dbo].DIM_POST_python;
DROP TABLE IF EXISTS [dbo].DIM_HASHTAG_python;
DROP TABLE IF EXISTS [dbo].DIM_MEDIA_python;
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
DROP TABLE IF EXISTS [Group_ID_21].DIM_EVENT_TYPE_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_CATEGORY_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_USER_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_TIME_IS;
DROP TABLE IF EXISTS [Group_ID_21].DIM_DATE_IS;
GO

-- =====================================================================
-- 2. Tables ending in _python
-- =====================================================================
CREATE TABLE [Group_ID_21].DIM_DATE_python (
    date_key     INT NOT NULL,
    full_date    DATE NOT NULL,
    day          TINYINT NOT NULL,
    day_of_week  TINYINT NOT NULL,
    day_name     NVARCHAR(10) NOT NULL,
    month        TINYINT NOT NULL,
    month_name   NVARCHAR(10) NOT NULL,
    month_key    INT NOT NULL,
    quarter      TINYINT NOT NULL,
    year         SMALLINT NOT NULL,
    season       NVARCHAR(10) NOT NULL,
    season_year  SMALLINT NOT NULL,
    CONSTRAINT PK_DIM_DATE_python PRIMARY KEY (date_key),
    CONSTRAINT UQ_DIM_DATE_python_full_date UNIQUE (full_date)
);
GO

CREATE TABLE [Group_ID_21].DIM_TIME_python (
    time_key     INT NOT NULL,
    hour         SMALLINT NOT NULL,
    hour_label   NVARCHAR(7) NOT NULL,
    day_night    NVARCHAR(7) NOT NULL,
    part_of_day  NVARCHAR(10) NOT NULL,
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
    same_account_as    BIGINT NULL,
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

CREATE TABLE [Group_ID_21].DIM_MEDIA_python (
    media_key       INT NOT NULL,
    media_id        BIGINT NOT NULL,
    file_extension  NVARCHAR(10) NOT NULL,
    file_type       NVARCHAR(5) NOT NULL,
    est_size_kb     INT NOT NULL,
    uploaded_at     DATETIME2(3) NULL,
    CONSTRAINT PK_DIM_MEDIA_python PRIMARY KEY (media_key),
    CONSTRAINT UQ_DIM_MEDIA_python_media_id UNIQUE (media_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_HASHTAG_python (
    hashtag_key  INT NOT NULL,
    hashtag      NVARCHAR(500) NOT NULL,  -- widened 22 Nov: one hashtag has 464 characters
    CONSTRAINT PK_DIM_HASHTAG_python PRIMARY KEY (hashtag_key),
    CONSTRAINT UQ_DIM_HASHTAG_python_hashtag UNIQUE (hashtag)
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
    created_at                DATETIME2(3) NULL,
    created_date_key          INT NOT NULL,
    created_time_key          INT NOT NULL,
    original_post_id          BIGINT NULL,
    original_author_user_key  INT NULL,
    reposts_trump             BIT NOT NULL,
    quoted_post_id            BIGINT NULL,
    has_media                 BIT NULL,
    like_count                BIGINT NULL,
    retruth_count             BIGINT NULL,
    reply_count               BIGINT NULL,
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

CREATE TABLE [Group_ID_21].BRIDGE_POST_MEDIA_python (
    post_key   INT NOT NULL,
    media_key  INT NOT NULL,
    CONSTRAINT PK_BRIDGE_POST_MEDIA_python PRIMARY KEY (post_key, media_key),
    CONSTRAINT FK_BRIDGE_POST_MEDIA_python_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_python(post_key),
    CONSTRAINT FK_BRIDGE_POST_MEDIA_python_media_key FOREIGN KEY (media_key) REFERENCES [Group_ID_21].DIM_MEDIA_python(media_key)
);
GO

CREATE TABLE [Group_ID_21].BRIDGE_POST_HASHTAG_python (
    post_key     INT NOT NULL,
    hashtag_key  INT NOT NULL,
    found_in     NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_BRIDGE_POST_HASHTAG_python PRIMARY KEY (post_key, hashtag_key),
    CONSTRAINT FK_BRIDGE_POST_HASHTAG_python_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_python(post_key),
    CONSTRAINT FK_BRIDGE_POST_HASHTAG_python_hashtag_key FOREIGN KEY (hashtag_key) REFERENCES [Group_ID_21].DIM_HASHTAG_python(hashtag_key)
);
GO

CREATE TABLE [Group_ID_21].FACT_EVENTS_python (
    event_key           BIGINT NOT NULL,
    event_id            BIGINT NOT NULL,
    event_type_key      INT NOT NULL,
    post_key            INT NOT NULL,
    actor_user_key      INT NOT NULL,
    author_user_key     INT NOT NULL,
    date_key            INT NOT NULL,
    time_key            INT NOT NULL,
    event_time          DATETIME2(3) NULL,
    is_repeat           BIT NOT NULL,
    date_usable         BIT NOT NULL,
    time_of_day_usable  BIT NOT NULL,
    time_from_post      BIT NOT NULL,
    dominant_post       BIT NOT NULL,
    CONSTRAINT PK_FACT_EVENTS_python PRIMARY KEY (event_key),
    CONSTRAINT UQ_FACT_EVENTS_python_event_id UNIQUE (event_id),
    CONSTRAINT FK_FACT_EVENTS_python_event_type_key FOREIGN KEY (event_type_key) REFERENCES [Group_ID_21].DIM_EVENT_TYPE_python(event_type_key),
    CONSTRAINT FK_FACT_EVENTS_python_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_python(post_key),
    CONSTRAINT FK_FACT_EVENTS_python_actor_user_key FOREIGN KEY (actor_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_FACT_EVENTS_python_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_python(user_key),
    CONSTRAINT FK_FACT_EVENTS_python_date_key FOREIGN KEY (date_key) REFERENCES [Group_ID_21].DIM_DATE_python(date_key),
    CONSTRAINT FK_FACT_EVENTS_python_time_key FOREIGN KEY (time_key) REFERENCES [Group_ID_21].DIM_TIME_python(time_key)
);
GO

-- =====================================================================
-- 3. Tables ending in _IS
-- =====================================================================
CREATE TABLE [Group_ID_21].DIM_DATE_IS (
    date_key     INT NOT NULL,
    full_date    DATE NOT NULL,
    day          TINYINT NOT NULL,
    day_of_week  TINYINT NOT NULL,
    day_name     NVARCHAR(10) NOT NULL,
    month        TINYINT NOT NULL,
    month_name   NVARCHAR(10) NOT NULL,
    month_key    INT NOT NULL,
    quarter      TINYINT NOT NULL,
    year         SMALLINT NOT NULL,
    season       NVARCHAR(10) NOT NULL,
    season_year  SMALLINT NOT NULL,
    CONSTRAINT PK_DIM_DATE_IS PRIMARY KEY (date_key),
    CONSTRAINT UQ_DIM_DATE_IS_full_date UNIQUE (full_date)
);
GO

CREATE TABLE [Group_ID_21].DIM_TIME_IS (
    time_key     INT NOT NULL,
    hour         SMALLINT NOT NULL,
    hour_label   NVARCHAR(7) NOT NULL,
    day_night    NVARCHAR(7) NOT NULL,
    part_of_day  NVARCHAR(10) NOT NULL,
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
    same_account_as    BIGINT NULL,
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

CREATE TABLE [Group_ID_21].DIM_MEDIA_IS (
    media_key       INT NOT NULL,
    media_id        BIGINT NOT NULL,
    file_extension  NVARCHAR(10) NOT NULL,
    file_type       NVARCHAR(5) NOT NULL,
    est_size_kb     INT NOT NULL,
    uploaded_at     DATETIME2(3) NULL,
    CONSTRAINT PK_DIM_MEDIA_IS PRIMARY KEY (media_key),
    CONSTRAINT UQ_DIM_MEDIA_IS_media_id UNIQUE (media_id)
);
GO

CREATE TABLE [Group_ID_21].DIM_HASHTAG_IS (
    hashtag_key  INT NOT NULL,
    hashtag      NVARCHAR(500) NOT NULL,  -- widened 22 Nov: one hashtag has 464 characters
    CONSTRAINT PK_DIM_HASHTAG_IS PRIMARY KEY (hashtag_key),
    CONSTRAINT UQ_DIM_HASHTAG_IS_hashtag UNIQUE (hashtag)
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
    created_at                DATETIME2(3) NULL,
    created_date_key          INT NOT NULL,
    created_time_key          INT NOT NULL,
    original_post_id          BIGINT NULL,
    original_author_user_key  INT NULL,
    reposts_trump             BIT NOT NULL,
    quoted_post_id            BIGINT NULL,
    has_media                 BIT NULL,
    like_count                BIGINT NULL,
    retruth_count             BIGINT NULL,
    reply_count               BIGINT NULL,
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

CREATE TABLE [Group_ID_21].BRIDGE_POST_MEDIA_IS (
    post_key   INT NOT NULL,
    media_key  INT NOT NULL,
    CONSTRAINT PK_BRIDGE_POST_MEDIA_IS PRIMARY KEY (post_key, media_key),
    CONSTRAINT FK_BRIDGE_POST_MEDIA_IS_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_IS(post_key),
    CONSTRAINT FK_BRIDGE_POST_MEDIA_IS_media_key FOREIGN KEY (media_key) REFERENCES [Group_ID_21].DIM_MEDIA_IS(media_key)
);
GO

CREATE TABLE [Group_ID_21].BRIDGE_POST_HASHTAG_IS (
    post_key     INT NOT NULL,
    hashtag_key  INT NOT NULL,
    found_in     NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_BRIDGE_POST_HASHTAG_IS PRIMARY KEY (post_key, hashtag_key),
    CONSTRAINT FK_BRIDGE_POST_HASHTAG_IS_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_IS(post_key),
    CONSTRAINT FK_BRIDGE_POST_HASHTAG_IS_hashtag_key FOREIGN KEY (hashtag_key) REFERENCES [Group_ID_21].DIM_HASHTAG_IS(hashtag_key)
);
GO

CREATE TABLE [Group_ID_21].FACT_EVENTS_IS (
    event_key           BIGINT NOT NULL,
    event_id            BIGINT NOT NULL,
    event_type_key      INT NOT NULL,
    post_key            INT NOT NULL,
    actor_user_key      INT NOT NULL,
    author_user_key     INT NOT NULL,
    date_key            INT NOT NULL,
    time_key            INT NOT NULL,
    event_time          DATETIME2(3) NULL,
    is_repeat           BIT NOT NULL,
    date_usable         BIT NOT NULL,
    time_of_day_usable  BIT NOT NULL,
    time_from_post      BIT NOT NULL,
    dominant_post       BIT NOT NULL,
    CONSTRAINT PK_FACT_EVENTS_IS PRIMARY KEY (event_key),
    CONSTRAINT UQ_FACT_EVENTS_IS_event_id UNIQUE (event_id),
    CONSTRAINT FK_FACT_EVENTS_IS_event_type_key FOREIGN KEY (event_type_key) REFERENCES [Group_ID_21].DIM_EVENT_TYPE_IS(event_type_key),
    CONSTRAINT FK_FACT_EVENTS_IS_post_key FOREIGN KEY (post_key) REFERENCES [Group_ID_21].DIM_POST_IS(post_key),
    CONSTRAINT FK_FACT_EVENTS_IS_actor_user_key FOREIGN KEY (actor_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_FACT_EVENTS_IS_author_user_key FOREIGN KEY (author_user_key) REFERENCES [Group_ID_21].DIM_USER_IS(user_key),
    CONSTRAINT FK_FACT_EVENTS_IS_date_key FOREIGN KEY (date_key) REFERENCES [Group_ID_21].DIM_DATE_IS(date_key),
    CONSTRAINT FK_FACT_EVENTS_IS_time_key FOREIGN KEY (time_key) REFERENCES [Group_ID_21].DIM_TIME_IS(time_key)
);
GO

-- =====================================================================
-- Check: 22 tables, all in one schema
-- =====================================================================
SELECT TABLE_SCHEMA, TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
  AND (TABLE_NAME LIKE 'DIM[_]%' OR TABLE_NAME LIKE 'BRIDGE[_]%' OR TABLE_NAME LIKE 'FACT[_]%')
ORDER BY TABLE_NAME;
GO
