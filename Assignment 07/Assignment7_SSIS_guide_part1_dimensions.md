# Assignment 7: SSIS build guide, part 1 (the dimensions)

These are the steps we followed to build the SSIS package **`Load_Dimensions.dtsx`**, click by click. It loads the 10 dimension and bridge CSVs from Assignment 4 (`dw_csv`) into the `_IS` tables. Part 2 (the fact table from the server's 39.5 million events) comes once this works.

> **Version note (2 Dec):** written for schema v4 (23 Nov). The saved packages are this guide plus the changes in part 3 (schema v5) and part 4 (schema v6); where they differ, the later part wins.

**Before you start:** VPN on; Visual Studio with *SQL Server Integration Services Projects 2022+*; the CSVs in the folder `dw_csv` of your copy of the repository (for example `C:\Users\<you>\GitHub\LDS-repo\dw_csv`), written by Assignment 4.

**Order of work:** sections 1-3 once; section 4 builds and tests the smallest table; section 5 repeats it for the other nine. Section 6 joins and runs everything; section 7 checks the result.

---

## 0. The Visual Studio screen in 2 minutes

When a package (`.dtsx`) is open, you see:

| Where | What | How to open it if it is missing |
|---|---|---|
| Middle | **The package designer**, with tabs at the top: **Control Flow**, **Data Flow**, Parameters, Event Handlers, Package Explorer | double-click the `.dtsx` in Solution Explorer |
| Left | **SSIS Toolbox**: the boxes you drag into the designer | menu **Extensions -> SSIS -> SSIS Toolbox** (or right-click the empty designer -> *SSIS Toolbox*) |
| Right | **Solution Explorer**: the project, its packages and connection managers | **View -> Solution Explorer** |
| Bottom of the designer | **Connection Managers** area: the connections this package uses | always there under the designer |
| Bottom | **Output** / **Error List** | **View -> Output** |

Two ideas:
- **Control Flow** = the steps, in order (run this SQL, then load this table, then that one). Each step is a *task* (a box); green arrows set the order.
- **Data Flow** = what happens *inside* one "Data Flow Task": rows come from a **source** (a CSV), may be changed (e.g. converted), and go to a **destination** (a table). Double-clicking a Data Flow Task opens its Data Flow tab.

**Running and stopping (important):** when you run something, Visual Studio goes into *debug mode*: boxes get a green tick (success) or red cross (error), and **you cannot edit anything until you stop it**. Stop with the red square **■ Stop Debugging** in the toolbar, or **Shift+F5**. Errors are listed in the **Progress** tab (it appears next to the designer tabs while running; after stopping it is called **Execution Results**).

**Running one table twice:** *Execute Task* on a single Data Flow **adds** its rows to what the table already holds. A second run of the same table fails with *Violation of PRIMARY KEY ... duplicate key*: nothing is broken, the rows are simply there already. To load it again, first run **Empty _IS tables** (right-click -> *Execute Task*; it empties all the `_IS` tables), or run the whole package with **F5**, which always starts by emptying.

---

## 1. Project

Project `Assignment7_SSIS` in `LDS-repo\Assignment 07`, TargetServerVersion **SQL Server 2022**, package renamed **`Load_Dimensions.dtsx`**. Open it by double-clicking it in Solution Explorer.

## 2. Database connection `DW`

OLE DB connection to `131.114.50.57`, user `Group_ID_21`, *Allow saving password*, **All** page: *Use Encryption for Data* = Mandatory, *Trust Server Certificate* = True; Initial catalog `Group_ID_21_DB`. Renamed `DW`. It's in **Solution Explorer -> Connection Managers** (a project connection, shared by every package). To run, the password has to be saved locally. The committed files never hold it (see *Running the project on another computer* in the README).

## 3. Step one of the package: empty the `_IS` tables

1. Open the **Control Flow** tab.
2. In the **SSIS Toolbox**, under *Favorites* or *Common*, find **Execute SQL Task** and **drag it onto the designer**.
3. **Double-click** the box. The *Execute SQL Task Editor* opens on **General**:
   - **Name**: `Empty _IS tables`
   - **Connection**: click the field -> pick **DW**
   - **SQLSourceType**: Direct input
   - **SQLStatement**: click the field, then the **...** button at its right -> paste the text below -> OK
   ```sql
   DELETE FROM Group_ID_21.FACT_EVENTS_IS;
   DELETE FROM Group_ID_21.BRIDGE_POST_HASHTAG_IS;
   DELETE FROM Group_ID_21.BRIDGE_POST_MEDIA_IS;
   DELETE FROM Group_ID_21.DIM_POST_IS;
   DELETE FROM Group_ID_21.DIM_HASHTAG_IS;
   DELETE FROM Group_ID_21.DIM_MEDIA_IS;
   DELETE FROM Group_ID_21.DIM_USER_IS;
   DELETE FROM Group_ID_21.DIM_CATEGORY_IS;
   DELETE FROM Group_ID_21.DIM_EVENT_TYPE_IS;
   DELETE FROM Group_ID_21.DIM_TIME_IS;
   DELETE FROM Group_ID_21.DIM_DATE_IS;
   ```
   (Facts and bridges first, so no foreign key is broken. This is the only SQL in the package; it runs on the server and makes the package safe to run again.)
4. Click **OK**.
5. **Test it:** right-click the box -> **Execute Task**. It gets a **green tick**. Then **Stop Debugging** (■ or Shift+F5).
   - Red cross instead? Open the **Progress** tab and read the red lines (most likely a connection setting), then stop debugging and fix it.
6. **Save**: Ctrl+S.

## 4. The first table, as a test: `DIM_EVENT_TYPE`

### 4a. A Data Flow Task in the Control Flow

1. **Control Flow** tab -> drag a **Data Flow Task** from the Toolbox onto the designer, under the SQL box.
2. Click its name once (or right-click -> *Rename*) and call it `DIM_EVENT_TYPE`.
3. **Connect the order:** click the *Empty _IS tables* box; a **green arrow** appears under it; drag the arrow's tip onto `DIM_EVENT_TYPE`. (Green = "run the next one only if this one succeeded".)
4. **Double-click** `DIM_EVENT_TYPE`: the **Data Flow** tab opens (empty). The Toolbox now shows data-flow components.

### 4b. The source: the CSV file

1. From the Toolbox, under *Other Sources*, drag **Flat File Source** onto the Data Flow. (Not the *Source Assistant*.)
2. Double-click it -> **Flat File Source Editor** -> next to *Flat file connection manager* click **New...**. The **Flat File Connection Manager Editor** opens:
   - **General** page
     - *Connection manager name*: `dim_event_type`
     - *File name*: **Browse...** -> go to `LDS-repo\dw_csv` -> set the file-type filter at the bottom right to **CSV files (*.csv)** (or *All files*) -> pick `dim_event_type.csv`
     - *Code page*: **65001 (UTF-8)**
     - *Format*: **Delimited**
     - *Text qualifier*: type **`"`** (one double quote)
     - *Header row delimiter*: **{CR}{LF}**; *Header rows to skip*: 0
     - tick **Column names in the first data row**
   - **Columns** page: *Row delimiter* **{CR}{LF}**, *Column delimiter* **Comma {,}**. The preview shows the 4 rows in 4 columns (`event_type_key`, `event_type_code`, `event_type_name`, `description`): that means the file is read right.
   - **Advanced** page: the columns are listed on the left. Click one and its properties show on the right. Set each as in the table of section 8 (D3):
     - `event_type_key` -> *DataType* **four-byte signed integer [DT_I4]**
     - `event_type_code` -> *DataType* **Unicode string [DT_WSTR]**, *OutputColumnWidth* **5**
     - `event_type_name` -> **Unicode string [DT_WSTR]**, width **50**
     - `description` -> **Unicode string [DT_WSTR]**, width **255**
     
     Do **not** press *Suggest Types* (it guesses from 100 rows and makes texts too short).
   - **OK** (back in the Flat File Source Editor).
3. Still in the **Flat File Source Editor**, on the *Connection Manager* page tick **Retain null values from the source as null values in the data flow** (an empty field becomes NULL, as in Assignment 5).
4. **Columns** page: all 4 ticked -> **OK**.

### 4c. The destination: the table

1. From the Toolbox, under *Other Destinations*, drag **OLE DB Destination** under the source. (Not the *Destination Assistant*.)
2. Click the **Flat File Source**: a **blue arrow** appears under it; drag its tip onto the **OLE DB Destination**. (Blue = the rows; red = rows with errors, not used.)
3. Double-click the **OLE DB Destination** -> **OLE DB Destination Editor**:
   - **Connection Manager** page
     - *OLE DB connection manager*: **DW**
     - *Data access mode*: **Table or view - fast load**
     - *Name of the table or the view*: open the list -> **`[Group_ID_21].[DIM_EVENT_TYPE_IS]`**
     - tick **Keep nulls**, **Table lock**, **Check constraints**
     - *Rows per batch*: `10000`; *Maximum insert commit size*: `10000`
   - **Mappings** page: each *Input Column* is joined by a line to the *Destination Column* of the same name (4 lines). If one is `<ignore>`, pick its column in the list below.
   - **OK**.
4. **Run the test:** go back to the **Control Flow** tab -> right-click `DIM_EVENT_TYPE` -> **Execute Task**. Then open the **Data Flow** tab: both boxes have a green tick and the arrow says **4 rows**. **Stop Debugging**, then **Ctrl+S**.
   - If the destination shows *cannot convert between unicode and non-unicode string data types*: a text column was left as *string [DT_STR]* in the Advanced page; set it to *Unicode string [DT_WSTR]*.
   - A yellow warning triangle about truncation is only a warning. A red cross is an error (read it in *Progress*).

**Once this is green**, we know the connection, the CSV settings and the destination settings all work. The other nine tables use the same steps.

## 5. The other nine tables

For each table, in this order: `DIM_DATE`, `DIM_TIME`, `DIM_CATEGORY`, `DIM_USER`, `DIM_MEDIA`, `DIM_HASHTAG`, `DIM_POST`, `BRIDGE_POST_MEDIA`, `BRIDGE_POST_HASHTAG`:

1. **Control Flow** -> drag a new **Data Flow Task**, name it after the table.
2. Inside it: **Flat File Source** with a **new** Flat File connection for its CSV (section 4b: same General/Columns settings; on the Advanced page the types of section 8) and *Retain null values* ticked.
3. **Only `DIM_USER` and `DIM_POST`** (they have 0/1 flag columns going into `bit` columns): put a **Data Conversion** between source and destination:
   - Toolbox -> *Common* -> drag **Data Conversion**; blue arrow source -> Data Conversion; blue arrow Data Conversion -> destination.
   - Double-click it: tick each flag column listed under the table in section 8; for each, *Data Type* **Boolean [DT_BOOL]**. *Output Alias* stays `Copy of <name>` -> OK.
   - In the destination's **Mappings**, for each flag column choose the input `Copy of <name>` instead of the original.
4. **OLE DB Destination** as in 4c, with the table `[Group_ID_21].[<TABLE>_IS]`.
5. Test this table alone (right-click -> *Execute Task*), check the row count on the arrow, **Stop Debugging**, **Ctrl+S**. Do `DIM_USER` alone before `DIM_POST`: it is the first table with flags and NULLs.

**Shortcut:** in the Control Flow you can select a finished Data Flow Task, **Ctrl+C / Ctrl+V**, rename the copy, and inside it only change the Flat File connection (in the source editor pick the new connection), the types, and the destination table (then re-check *Mappings*). Each CSV still needs its own Flat File connection.

## 6. The order, and the full run

1. In the **Control Flow**, connect the boxes with green arrows in this order:
   ```
   Empty _IS tables → DIM_DATE → DIM_TIME → DIM_EVENT_TYPE → DIM_CATEGORY → DIM_USER → DIM_MEDIA
   → DIM_HASHTAG → DIM_POST → BRIDGE_POST_MEDIA → BRIDGE_POST_HASHTAG
   ```
   (Dimensions before posts, posts before the bridges: every foreign key exists when its row arrives.) To move an arrow, click it and press Delete, then draw a new one.
2. Run everything: **Start** (green ▶ in the toolbar) or **F5**. Every box gets a green tick, one after the other. Expected rows on the Data Flow arrows: `DIM_DATE` 1,691; `DIM_TIME` 25; `DIM_EVENT_TYPE` 4; `DIM_CATEGORY` 15; `DIM_USER` 487,297; `DIM_MEDIA` 184,876; `DIM_HASHTAG` 71,962; `DIM_POST` 929,592; `BRIDGE_POST_MEDIA` 155,188; `BRIDGE_POST_HASHTAG` 1,500,400.
3. **Stop Debugging**, **Save All** (Ctrl+Shift+S).

## 7. Check in SSMS

Open `Assignment 07\Assignment7_check_dimensions.sql` in SSMS (File -> Open -> File...) and press **Execute** (F5). One row per table: `rows_python` = `rows_IS`, and `only_in_python` = `only_in_IS` = **0** everywhere. That proves the `_IS` dimensions are identical to the `_python` ones of Assignment 5 (same CSVs, same keys).

## 8. Column types per file (the Advanced page of each Flat File connection)

**"NULL allowed" is for information only: there is nothing to set per column.** It marks the columns that may be empty in the file. Two ticks you set once per Data Flow make an empty field arrive as NULL: **Retain null values from the source as null values in the data flow** (Flat File Source, section 4b step 3) and **Keep nulls** (OLE DB Destination, section 4c). Which columns may be NULL is already decided by the table itself (schema v4). An empty value in a column without "yes" would make the load fail, which the CSV checks of Assignments 4 and 5 already ruled out.

### D1. `dim_date.csv` -> `DIM_DATE_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `date_key` | four-byte signed integer [DT_I4] |  |
| `full_date` | database date [DT_DBDATE] |  |
| `day` | single-byte unsigned integer [DT_UI1] |  |
| `day_of_week` | single-byte unsigned integer [DT_UI1] |  |
| `day_name` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
| `month` | single-byte unsigned integer [DT_UI1] |  |
| `month_name` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
| `month_key` | four-byte signed integer [DT_I4] |  |
| `quarter` | single-byte unsigned integer [DT_UI1] |  |
| `year` | two-byte signed integer [DT_I2] |  |
| `season` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
| `season_year` | two-byte signed integer [DT_I2] |  |

### D2. `dim_time.csv` -> `DIM_TIME_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `time_key` | four-byte signed integer [DT_I4] |  |
| `hour` | two-byte signed integer [DT_I2] |  |
| `hour_label` | Unicode string [DT_WSTR], OutputColumnWidth 7 |  |
| `day_night` | Unicode string [DT_WSTR], OutputColumnWidth 7 |  |
| `part_of_day` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |

### D3. `dim_event_type.csv` -> `DIM_EVENT_TYPE_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `event_type_key` | four-byte signed integer [DT_I4] |  |
| `event_type_code` | Unicode string [DT_WSTR], OutputColumnWidth 5 |  |
| `event_type_name` | Unicode string [DT_WSTR], OutputColumnWidth 50 |  |
| `description` | Unicode string [DT_WSTR], OutputColumnWidth 255 | yes |

### D4. `dim_category.csv` -> `DIM_CATEGORY_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `category_key` | four-byte signed integer [DT_I4] |  |
| `category_id` | four-byte signed integer [DT_I4] |  |
| `category_code` | Unicode string [DT_WSTR], OutputColumnWidth 50 | yes |
| `category_name` | Unicode string [DT_WSTR], OutputColumnWidth 150 |  |
| `category_kind` | Unicode string [DT_WSTR], OutputColumnWidth 20 | yes |
| `definition` | Unicode string [DT_WSTR], OutputColumnWidth 500 | yes |

### D5. `dim_user.csv` -> `DIM_USER_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `user_key` | four-byte signed integer [DT_I4] |  |
| `user_id` | eight-byte signed integer [DT_I8] | yes |
| `username` | Unicode string [DT_WSTR], OutputColumnWidth 100 | yes |
| `follower_count` | eight-byte signed integer [DT_I8] | yes |
| `following_count` | eight-byte signed integer [DT_I8] | yes |
| `created_month` | database date [DT_DBDATE] | yes |
| `is_profiled` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |
| `counts_unreliable` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |
| `same_account_as` | eight-byte signed integer [DT_I8] | yes |
| `is_unknown` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |

Data Conversion: `is_profiled`, `counts_unreliable`, `is_unknown` -> Boolean [DT_BOOL]. Map the converted copies (`Copy of ...`) to the table's columns.

### D6. `dim_media.csv` -> `DIM_MEDIA_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `media_key` | four-byte signed integer [DT_I4] |  |
| `media_id` | eight-byte signed integer [DT_I8] |  |
| `file_extension` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
| `file_type` | Unicode string [DT_WSTR], OutputColumnWidth 5 |  |
| `est_size_kb` | four-byte signed integer [DT_I4] |  |
| `uploaded_at` | database timestamp with precision [DT_DBTIMESTAMP2], scale 3 | yes |

### D7. `dim_hashtag.csv` -> `DIM_HASHTAG_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `hashtag_key` | four-byte signed integer [DT_I4] |  |
| `hashtag` | Unicode string [DT_WSTR], OutputColumnWidth 500 |  |

### D8. `dim_post.csv` -> `DIM_POST_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `post_key` | four-byte signed integer [DT_I4] |  |
| `post_id` | eight-byte signed integer [DT_I8] |  |
| `external_id` | Unicode string [DT_WSTR], OutputColumnWidth 64 | yes |
| `post_source` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
| `scrape_year` | two-byte signed integer [DT_I2] | yes |
| `post_kind` | Unicode string [DT_WSTR], OutputColumnWidth 20 |  |
| `author_user_key` | four-byte signed integer [DT_I4] |  |
| `category_key` | four-byte signed integer [DT_I4] |  |
| `category_source` | Unicode string [DT_WSTR], OutputColumnWidth 30 | yes |
| `category_confidence` | Unicode string [DT_WSTR], OutputColumnWidth 10 | yes |
| `model_probability` | numeric [DT_NUMERIC], precision 4, scale 3 | yes |
| `created_at` | database timestamp with precision [DT_DBTIMESTAMP2], scale 3 | yes |
| `created_date_key` | four-byte signed integer [DT_I4] |  |
| `created_time_key` | four-byte signed integer [DT_I4] |  |
| `original_post_id` | eight-byte signed integer [DT_I8] | yes |
| `original_author_user_key` | four-byte signed integer [DT_I4] | yes |
| `reposts_trump` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |
| `quoted_post_id` | eight-byte signed integer [DT_I8] | yes |
| `has_media` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] | yes |
| `like_count` | eight-byte signed integer [DT_I8] | yes |
| `retruth_count` | eight-byte signed integer [DT_I8] | yes |
| `reply_count` | eight-byte signed integer [DT_I8] | yes |
| `has_copied_counters` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |
| `dominant_post` | single-byte unsigned integer [DT_UI1] -> Data Conversion to Boolean [DT_BOOL] |  |

Data Conversion: `reposts_trump`, `has_media`, `has_copied_counters`, `dominant_post` -> Boolean [DT_BOOL]; map the converted copies (`Copy of ...`) to the table's columns.

### D9. `bridge_post_media.csv` -> `BRIDGE_POST_MEDIA_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `post_key` | four-byte signed integer [DT_I4] |  |
| `media_key` | four-byte signed integer [DT_I4] |  |

### D10. `bridge_post_hashtag.csv` -> `BRIDGE_POST_HASHTAG_IS`

| Column | DataType in the Flat File connection (Advanced) | NULL allowed |
|---|---|---|
| `post_key` | four-byte signed integer [DT_I4] |  |
| `hashtag_key` | four-byte signed integer [DT_I4] |  |
| `found_in` | Unicode string [DT_WSTR], OutputColumnWidth 10 |  |
