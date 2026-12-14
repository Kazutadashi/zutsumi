# Zutsumi data in Python

A small package that turns a Zutsumi data folder into pandas tables, with
every change and deletion already applied, so you see the same thing as
the app. Its only dependency is pandas (plus pyarrow, optionally, for
Parquet files).

Every column of every table is described in the codebook
(`zutsumi/codebook.py`): its type, its meaning, its unit as a
[UCUM](https://ucum.org) code, and, where one fits, its code in a
recognized vocabulary: INFOODS tagnames and USDA FoodData Central ids
for nutrients, LOINC for body weight and daily steps. The tables use
the codebook's types, so a column's dtype never depends on whether it
happens to hold values.

## Get your data onto your computer

Copy the whole data folder (the one holding `events/`) to your computer,
or let your sync tool do it. The app never needs to be running. The
`backups/` folder can stay behind: it only repeats what is in `events/`.

## Install

From this `python` folder:

```
pip install .
pip install ".[parquet]"    # also write Parquet files
```

Or skip installing: run Python from this folder, or add it to
`sys.path`, and `import zutsumi` works.

## Use

```python
import zutsumi

data = zutsumi.load("/path/to/data")
print(data.summary())       # what was loaded, and anything odd

daily = data.daily()        # one row per day, every module side by side
daily["sleep_before_h"].rolling(28).mean().plot()
```

| Method | One row per | Notes |
| --- | --- | --- |
| `daily()` | day | Whether anything was logged (`any_logged`, `habits_logged`, `food_logged`, `exercise_logged`, `sleep_logged`), habits done, food totals, sleep times, sets, steps, weight, the energy limit. Every calendar day is present, so gaps show; see "Missing data" below. |
| `habits()` | habit | Including deleted ones (`deleted`). |
| `habit_entries()` | habit and day | The latest value counts. `True` done, `False` said no; no row means nothing recorded. |
| `habit_days()` | day | The habit grid: one column per habit. |
| `foods()` | food | Nutrients per 100 g or ml (vitamins and minerals too), the serving size, and the ingredients. |
| `food_entries()` | thing eaten | Nutrients for the amount eaten. A missing nutrient is unknown, never zero. When an entry gave only salt or only sodium, the other is worked out (salt = 2.5 × sodium). |
| `food_days()` | day | Totals; `<nutrient>_complete`: whether every entry that day gave that nutrient; `diary_complete`: the user's own mark that everything eaten that day is logged (empty if never marked). |
| `exercises()` | exercise | `measured_in` is `reps` or `seconds`. |
| `sets()` | set | `value` with `unit`, for every exercise. |
| `exercise_days()` | exercise and day | `sets`, `total`, `best`. |
| `exercise_goals()` | goal set | From `date` on: the days of the week planned (`monday` … `sunday`), `sets` × `value` in `unit`. |
| `steps()` | day | Steps walked. |
| `weights()` | day | Weight in kg. |
| `profile()` | one row | The latest sex, year of birth and height. |
| `energy_targets()` | limit set | The daily energy limit, from its `date` on (empty `energy_kcal`: no limit). |
| `nutrient_targets()` | goal set | The user's own amount a day of a nutrient (`nutrient`, `amount`, `kind`: `at_most` or `at_least`), from its `date` on, in place of the reference amount. |
| `sleep_days()` | day | Wake-up and falling asleep (exact, local, and as hours), sleep before the day, time zone changes, naps. |
| `naps()` | nap | |
| `logging_activity()` | day and module | How many events were written about the day, when the first and last were written, and how many days later the first came (`first_logged_days_after`). For studying how the data was logged. |
| `devices()` | device | When each device's data was last seen. |
| `events` | event | Everything, unprocessed, for anything the tables do not cover; with the `app_version` and `time_zone` (IANA name) each event was written with, when known. |
| `tables()` | | Every table above by name, as the export writes them. |

## Missing data

Zutsumi records what people logged, and people do not log everything. The
tables never fill a gap in for you:

- **Empty means not logged.** On a day nothing was logged in a module,
  its measurements (nutrients, sleep, steps, weight) and its counts
  (`food_entries`, `exercise_sets`, `habits_done`, `habits_marked`) are
  empty, never 0. The `*_logged` columns of `daily()` say plainly which
  modules have anything for each day.
- **`False` is a real answer.** A habit marked not done is `False`; a
  habit nobody marked has no row.
- **Logged is not the same as complete.** A day with one meal logged may
  be a day of one meal, or a day the rest was never written down, and
  the data cannot tell which. The same goes for workouts: a rest day and
  a day nobody logged look alike. Zutsumi does not guess; deciding which
  days to trust is part of the analysis.
- **Gaps are probably not random.** People tend to skip logging on
  busy, ill or off-plan days, so averages over logged days only can be
  too kind. `logging_activity()` shows how and when each day was logged
  (including days filled in from memory, days later), which helps to
  model this or to check how results change when unreliable days are
  left out.
- **Partial totals are marked.** Each day's nutrient total comes with
  `<nutrient>_complete`: whether every entry that day gave that
  nutrient.

Some common ways to handle it: analyze only days where the module was
logged; compare results with and without days logged late; and say in
the results how many days were used out of how many in the period.

Times come in two forms. `..._utc` columns are exact moments, right for
durations and ordering. `..._local` columns are the clock time where you
were, right for "what time do I go to bed?" across trips and daylight
saving. Hour columns such as `fell_asleep_h` count from that day's
midnight, so falling asleep at 01:00 the next morning is `25.0`.

Each docstring explains its table in detail: `help(zutsumi.food.food_days)`.

## Share your food list

```
python -m zutsumi share-foods /path/to/data /path/to/shared-foods
```

writes your foods, each as it is now (name, unit, label values, serving,
ingredients), into a folder of two files: `foods.csv`, in the columns of
the app's own `tables/foods.csv`, for any tool (a Zutsumi user copies it
into their data folder's `tables/` as `foods-shared.csv`, and the app
adds the foods); and `datapackage.json`, a Frictionless Data Package
describing every column with its UCUM unit and the nutrient's INFOODS
and USDA FoodData Central codes, licensed CC0. No device names or ids,
no times you made or changed them, and no deleted foods go into it.
Each food keeps its own id, so the same list shared twice adds nothing
twice. This repository's `foods/` folder is one, made this way.

A text cell that would start with `=`, `+`, `-` or `@` gets an
apostrophe in front, so spreadsheets never run it as a formula.
`zutsumi.read_shared_foods(path)` reads such a file with the values
exactly as logged.

The food list itself is read from `tables/foods.csv` (see
`zutsumi.tables.read_table`), with any sync conflict copy merged in.

## Export: for any other program

```
python -m zutsumi export /path/to/data /path/to/export-folder
```

or `data.export("/path/to/export-folder")` writes a folder that explains
itself:

| File | What |
| --- | --- |
| `<table>.csv` | Every table, one row per record; dates as `YYYY-MM-DD`, moments in UTC as `YYYY-MM-DDTHH:MM:SS.sss+00:00`. |
| `<table>.parquet` | The same tables in Apache Parquet, with each column's type kept (when pyarrow is installed; `--no-parquet` to skip). |
| `datapackage.json` | A [Frictionless Data Package](https://datapackage.org) (v2): every table and column with its type and description, and as extra properties its `unit` (UCUM) and `codes`. Frictionless tools validate and load it directly, in Python or R. |
| `codebook.csv` | The same descriptions as one table: `table`, `column`, `type`, `unit_ucum`, `description`, `infoods`, `usda_fdc_id`, `usda_fdc_number`, `loinc`. |
| `README.txt` | The rules that hold everywhere (empty means not recorded, never zero; what `date`, `_utc` and `_local` mean). |

`python -m zutsumi summary /path/to/data` prints what the folder holds.

## Try it without your own data

`examples/make_sample_data.py` makes four years of data for an invented
person, with the untidy parts of real use. `examples/overview.py` draws
charts from any data folder (it also needs matplotlib):

```
python examples/make_sample_data.py /tmp/zutsumi-sample
python examples/overview.py /tmp/zutsumi-sample /tmp/zutsumi-charts
```

## Writing your own reader

The format is described in full in `docs/data-format.md`. The folder
`example-data/` at the top of the repository is a small data folder
that holds every awkward case (conflict copies, a cut-off line, changes,
deletions, falling asleep after midnight, a time zone change). The tests in
`tests/` say exactly what a correct reader gets from it, so they double
as a checklist for a reader in another language.

## Tests

```
python -m unittest
```
