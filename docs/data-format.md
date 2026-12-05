# Data format

This document describes exactly how Ippo stores your data. It is written
for two kinds of readers:

- **People who want to use their own data**, for example in Python,
  a spreadsheet, or a text editor.
- **Contributors** who write code that reads or writes this data.

Format version: **1**


## Contents

1. [The big picture](#1-the-big-picture)
2. [Files and folders](#2-files-and-folders)
3. [Events](#3-events)
4. [Value types](#4-value-types)
5. [Changing and deleting things](#5-changing-and-deleting-things)
6. [Reading and merging](#6-reading-and-merging)
7. [Versions and compatibility](#7-versions-and-compatibility)
8. [Module: habits](#8-module-habits)
9. [Module: exercise](#9-module-exercise)
10. [Module: food](#10-module-food)
11. [Module: time tracking](#11-module-time-tracking)
12. [Module: sleep](#12-module-sleep)
13. [Module: body](#13-module-body)
14. [Using your data elsewhere](#14-using-your-data-elsewhere)


## 1. The big picture

Ippo never stores "the current state" of anything. Instead it keeps a
**log of events**: small records of things that happened, such as
"a habit was created" or "a set of 8 squats was done". The app works
out the current state by reading all events from oldest to newest.

This has a few useful effects:

- **Nothing is ever overwritten.** Fixing a mistake adds a new event;
  the old one stays. Your full history is always there.
- **Syncing loses nothing.** Every device adds to the same two files.
  If two devices write before the sync tool catches up, it keeps one
  version and saves the other as a conflict copy; readers read both,
  and the app gathers the copy back in.
- **The data is easy to analyze.** Each line is one plain JSON record,
  and the file is a complete, dated history.

Four rules guide every module:

1. **Record what happened, not a judgment.** Store "lights out at
   23:40", not "went to bed on time: yes". Goals live separately and
   can change without changing history.
2. **Everything has a stable id.** Entries point to the id of a habit,
   exercise, food or activity, never to its name. Renaming something
   does not break its history.
3. **Entries say which day they are about.** You might log yesterday's
   value this morning. The `date` field holds the day the entry counts
   for; `recorded_at` holds when it was typed.
4. **Units are fixed.** Weights are kilograms, energy is kilocalories,
   durations are seconds. Never "2 cups" or "1.5 hours".


## 2. Files and folders

You choose the data folder in the app. Ippo only reads and writes
inside it. The layout is:

```
<data folder>/
├── README.txt                        what these files are
├── events/
│   └── events.jsonl                  every event, from every device
├── tables/
│   └── foods.csv                     the food list, one row per food
└── backups/
    ├── 019a8f3c-0000-7000-8000-000000000001/
    │   └── 2026-11-01-events.jsonl   monthly snapshots, by device
    ├── tables/
    │   └── 2026-12-01-foods.csv      the table before a day's changes
    ├── gathered-2026-12-01-093005/   files the app gathered in
    │   └── 019a8f3c-…-000000000002.jsonl
    └── manual-2026-11-19-080530/     "Back up now"
        └── events.jsonl
```

There are two data files, both shared by every device:

- `events/events.jsonl`: **everything that happens** (a habit marked, a
  meal eaten, a set, a bedtime), as events, only ever added to;
- `tables/foods.csv`: **the food list**, one row per food, changed in
  place. It is the source of truth for foods; a meal eaten is an event
  that refers to a food by its `food_id` (and keeps its own copy of the
  food's values, so changing a food never changes what was eaten). See
  "Object tables" below.

### `events/events.jsonl`

- Every device **only appends** to it. Nothing already in it is changed
  or removed, with two exceptions the user confirms, each after a copy
  in `backups/`: "Clear all data" deletes it, and "Remove device" takes
  one old install's events out of it (see
  [Removing a device](#backupsremoved-devicesdevice-idjsonl)).
- Each event says which device wrote it (`device_id`, a random id made
  once per install, and `device_name`), so the devices can still be
  told apart.
- It is **one continuous log for all time**. It is never split by month
  or year. To take your data elsewhere, copy the data folder.

It grows by roughly 5 MB per year of daily use, so size is not a
concern.

**Any other file in `events/`** is gathered in: a sync tool's conflict
copy, or a file of an earlier layout (each device's own
`events/<device id>.jsonl`, or `events/foods.jsonl`). The app appends
the events `events.jsonl` lacks (by `id`), copies the whole file to
`backups/gathered-<date>-<time>/`, and only then removes it from
`events/`. Lines that are not events stay in that copy. Hidden files
(starting with `.`, a sync tool's unfinished downloads) are left
alone. A reader that does not gather (such as the Python package)
simply reads every file, which gives the same events.

### Object tables: `tables/<name>.csv`

Things that are changed in place and that people want as a plain table
are kept one row each in a CSV file in `tables/`. Today there is one:
the food list, `tables/foods.csv` (its columns are under "Module:
food").

- **CSV as RFC 4180 describes it**, UTF-8: a header row, commas between
  fields, a field in double quotes when it holds a comma, a quote or a
  line break (a quote inside is doubled). An empty field means not
  known, never zero.
- **The first column is the row's id** (a UUIDv7, such as `food_id`).
  Events refer to rows by it.
- **The last four columns are kept by the app**: `deleted` (`true` or
  `false`; a deleted thing keeps its row, so events that refer to it
  still find it), `created_at` and `updated_at` (timestamps, see
  "Timestamps"), and `updated_by` (the id of the device that made the
  last change).
- **Columns the app does not know are kept** (from a newer version, or
  added by hand) and written back as they were.
- **A change replaces the row.** Before the first change of each day,
  the file as it was is copied to `backups/tables/<date>-<name>.csv`.
  The new table is first written to a hidden draft beside the file
  (`.<name>.csv.draft`), then to the file, then the draft is removed;
  a draft left by an app stopped midway is merged in on the next read.
- **A sync tool's conflict copy** (two devices changed the table before
  syncing), any file in `tables/` whose name starts like the table's
  and ends in `.csv`, is merged in: every row of both, and of a row in
  both, the one with the later `updated_at`. The copy then goes to
  `backups/gathered-<date>-<time>/`. The same way, a shared food list
  copied into `tables/` (as `foods-shared.csv`, say) adds its foods.

What changed in a table, and when, is in the daily backups, not in the
file: a table holds the things as they are now. What was done with them
stays in the events.

### `backups/<device id>/<YYYY-MM-DD>-events.jsonl`

Once a month, the first time the app runs in a new month, each device
copies the event file into its own folder in `backups/`, named by the
date of the copy. (Backups from earlier layouts are named
`<YYYY-MM-DD>.jsonl` or `<YYYY-MM-DD>-foods.jsonl`.) Object tables are
backed up each day they change, in `backups/tables/` (see above).

Backups are only a safety net. **The app never reads them.** If a data
file is ever damaged, you can restore it from the latest backup by
hand. Backups contain events that are also in `events/`, so do not load
both into an analysis, or you will count things twice.

### `backups/manual-<YYYY-MM-DD>-<HHMMSS>/`

"Back up now" in Settings copies **every** file in `events/` and
`tables/` (and any conflict copy not gathered yet) into a new folder
named by the local date and time, the tables in its `tables/`. "Clear
all data" makes one of these first, then deletes the event files and
the tables.

"Restore a backup" in Settings lists these folders, newest first, and
adds a chosen one's events back. Each backed-up file goes back to the
file of the same name in `events/`, and only lines whose event `id` is
not already there are appended. So nothing is replaced or deleted,
events written since the backup stay, and restoring twice adds nothing
the second time. Lines that cannot be read stay in the backup and are
not copied. Each backed-up table goes beside the current one as
`<name>-restored.csv`, which the next read merges in row by row like a
conflict copy: a row changed since the backup keeps its newer version,
a row deleted or lost since comes back.

A backup made in an earlier layout (one file per device) is restored
the same way, into a file of that name, which the app then gathers into
`events.jsonl`.

### `backups/removed-devices/<device id>.jsonl`

"Remove device" in Settings › Devices is for an install no longer in
use, such as a phone given away or a test install. It copies every event
that device wrote (by `device_id`) into this file, then rewrites
`events/events.jsonl` without them; lines that are not events stay. The
device then leaves the app, the charts and the exports.

The file's name is the record of the removal: when gathering a conflict
copy, the app leaves out events of any device with a file here, so a
device that had not synced the removal yet cannot bring them back. (A
reader that does not gather, such as the Python package, would still
read such a conflict copy until the app has gathered it.)

To undo a removal, append the file's lines to `events/events.jsonl`
and delete the file. The events are as they were written, ids and all.

### `README.txt`

A short note saying what the folder holds, for anyone who finds it
without the app. The app writes it once if it is missing and never reads
it.

### Other files

Readers ignore anything else in the data folder, and ignore **hidden
files** (names starting with `.`) everywhere, including inside
`events/`. Sync tools use hidden files for their own work, for example
partly downloaded files.

Readers do read **every other file in `events/`**, whatever its name.
This matters because sync tools sometimes make conflict copies such as
`<device id>.sync-conflict-20261117-120000-ABCDEFG.jsonl`. Reading
those too means no event is ever lost; duplicates are removed by id
(see [section 6](#6-reading-and-merging)).


## 3. Events

### File encoding

Event files use [JSON Lines](https://jsonlines.org/):

- The text is UTF-8.
- Each line is one JSON object: one event.
- Lines end with a single newline character (`\n`).

Writers never write blank lines. Readers skip blank lines, in case a
person edits a file by hand.

Before appending, a writer checks that the file ends with `\n`. If it
does not (for example because the app was killed in the middle of a
write), the writer first adds a `\n`, so the damaged line stays on its
own and the new event starts on a fresh line.

### Event fields

Every event has these fields, in this order:

| Field | Type | Meaning |
| --- | --- | --- |
| `format_version` | integer | The version of this document the event follows. Currently `1`. |
| `id` | string | The event's unique id: a lowercase [UUIDv7](https://datatracker.ietf.org/doc/html/rfc9562). |
| `recorded_at` | string | When the event was written, as a [timestamp](#timestamps). |
| `device_id` | string | The id of the device that wrote the event. Always the same as the file name. |
| `device_name` | string | The device's name at the time, chosen by the user, for example `"my-phone"`. Only for display. |
| `app_version` | string, optional | The version of the app that wrote the event, for example `"0.1.0"`. Lets an analysis tell which app behavior produced a value. Missing in events written before it was recorded. |
| `time_zone` | string, optional | The [IANA time zone](https://www.iana.org/time-zones) the device was set to, for example `"Asia/Tokyo"`. The offset in each timestamp gives the exact moment; the zone name also tells a daylight saving change from a trip. Missing when the device could not say. |
| `module` | string | The module the event belongs to: `"habits"`, `"exercise"`, `"food"`, `"body"`, `"time_tracking"` or `"sleep"`. |
| `type` | string | What happened, for example `"habit_created"`. Each module lists its types below. |
| `data` | object | The details. Its fields depend on `module` and `type`. |

Example (one line in the file; wrapped here to fit):

```json
{"format_version":1,"id":"019a8f3c-5b2e-7c41-9d3a-2f6e8b1c4d5a",
 "recorded_at":"2026-11-17T21:04:11.123+09:00",
 "device_id":"019a8f3c-0000-7000-8000-000000000001","device_name":"my-phone",
 "app_version":"0.1.0","time_zone":"Asia/Tokyo",
 "module":"habits","type":"habit_entry_recorded",
 "data":{"habit_id":"019a8e10-1111-7000-8000-000000000001","date":"2026-11-17","value":12}}
```

### Ids

Ids are UUIDv7 strings, such as `019a8f3c-5b2e-7c41-9d3a-2f6e8b1c4d5a`.
A UUIDv7 starts with the time it was made, so sorting ids also roughly
sorts them by creation time. The rest is random, so two devices never
make the same id.

When an event **creates** something (a habit, a food, a logged set), the
new thing's id is **the id of the event that created it**. There is no
separate id field. Other events refer to it by that id.


## 4. Value types

These are the only kinds of values used inside `data`.

### Timestamps

An exact moment, written as [RFC 3339](https://datatracker.ietf.org/doc/html/rfc3339)
with milliseconds and the **local time zone offset**:

```
2026-11-17T21:04:11.123+09:00
2026-07-01T08:30:00.000-04:00
2026-01-05T12:00:00.000+00:00
```

The offset is required. It keeps both the local time (useful for "what
time of day do I do this?") and the exact moment (useful for ordering).
Writers always write `+00:00`, never `Z`, so every timestamp has the
same shape.

### Dates

A calendar day, `YYYY-MM-DD`, for example `"2026-11-17"`. Used for "the
day this entry counts for". It has no time zone: it is the day as you
lived it.

The app gives a new entry today's calendar date, a day starting at
midnight; it can be set to another day by hand. (Until 2026-12-05 the
app counted anything before 05:00 as the day before, and entries made
then keep that date: dates are never rewritten.) Sleep alone keeps a
night that runs to 05:00: a bedtime before 05:00 is the day before's
(see "Module: sleep").

### Times of day

A local clock time, `HH:MM` in 24-hour form, for example `"23:40"` or
`"06:05"`.

### Durations

Whole **seconds**, as an integer. 25 minutes is `1500`.

### Numbers

JSON numbers. Fixed units are part of the field name, for example
`weight_kg` or `energy_kcal`. Where the user chooses the unit (for
example a habit counted in "pages"), the unit is stored on the
definition as plain text and is only a label.

### Optional fields

A field marked *optional* may be missing or `null`. Both mean "not
given". Readers treat them the same.


## 5. Changing and deleting things

Things are never changed in place. Instead, three kinds of event
describe changes to something that was created earlier:

| Event type | `data` | Meaning |
| --- | --- | --- |
| `<thing>_changed` | `target_id`, `changes` | Sets the fields listed in `changes` to new values. Fields not listed stay as they were. |
| `<thing>_deleted` | `target_id` | The thing is deleted. It disappears from the app, but its events remain in the file. |
| `<thing>_restored` | `target_id` | Undoes a deletion. |

`target_id` is the id of the thing (the id of the event that created
it). Example: renaming a habit and changing its target.

```json
{"format_version":1,"id":"019a9000-...","recorded_at":"2026-11-20T08:00:00.000+09:00",
 "device_id":"...","device_name":"my-desktop","module":"habits","type":"habit_changed",
 "data":{"target_id":"019a8e10-1111-7000-8000-000000000001",
         "changes":{"name":"Read before bed","target":{"kind":"at_least","value":15}}}}
```

**When changes conflict**, for example you change the same field on two
devices before they sync, the change with the latest `recorded_at` wins
(see [section 6](#6-reading-and-merging)). Because changes list single
fields, changing *different* fields on two devices keeps both changes.
Each field in `changes` replaces that whole field: changing `target`
means giving the complete new `target` object.

To keep the format small, each module lists which of its things support
`_changed`, `_deleted` and `_restored`.


## 6. Reading and merging

To build the current state, a reader:

1. **Lists** every non-hidden file in `events/`.
2. **Reads** each file line by line. A line that is not valid JSON, or
   that is missing a required field, is **skipped**, and the user is
   told how many lines were skipped and in which file. The file itself
   is never changed.
3. **Removes duplicates by `id`.** The same event can appear twice, for
   example in a sync conflict copy. Events with the same id are the
   same event; one copy is kept.
4. **Sorts** all events by `recorded_at` (as an exact moment, so
   offsets are taken into account). Events with the same moment are
   sorted by `id`, so every device gets exactly the same order.
   (A writer makes each of its events at least one millisecond later
   than its previous one, so events from one device keep the order in
   which they were made.)
5. **Applies** the events in that order. Later events win over earlier
   ones.

This is "last writer wins", using each device's clock. It is simple and
works well for one person using a few devices. If a device's clock is
badly wrong, its events can land in the wrong place, so the app warns
about events dated in the future.

### Last seen

For each device, the app shows the latest `recorded_at` of the events
that device wrote. This tells you whether sync has caught up. For
example, if your phone's last event is from yesterday but you logged
something on it this morning, the sync has not finished yet.


## 7. Versions and compatibility

Your devices may run different versions of Ippo, for example an older
version on a phone. The rules below make sure that never loses data.

**Inside format version 1**, changes may only *add* things:

- new event types,
- new optional fields in `data`,
- new allowed values (for example a new habit value type).

Readers therefore **skip what they do not know**:

- an unknown `module` or `type`: the event is skipped;
- an unknown field: the field is ignored;
- an unknown value (for example an unknown `value_type`): the thing
  using it is shown as "not supported by this version".

In each case the app tells the user that some data needs a newer
version. Skipped events still stay in the file, so a newer version will
show them.

**A new format version** (2, 3, ...) is only needed for a change that
old readers would misunderstand, such as changing what an existing
field means. Readers skip events with a `format_version` higher than
they know and warn the user. A newer app must always be able to read
every older format version.


## 8. Module: habits

`module` is `"habits"`.

A habit is something you want to do regularly. Each day, you can
record a value for it.

### Things in this module

| Thing | Created by | `_changed` | `_deleted` / `_restored` |
| --- | --- | --- | --- |
| habit | `habit_created` | yes | yes |
| habit entry | `habit_entry_recorded` | no (record again instead) | `_deleted` only |

### `habit_created`

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | For example `"Read"`. |
| `value_type` | string | What is recorded each day: `"yes_no"`, `"number"`, `"duration"` or `"time_of_day"`. Cannot be changed later. |
| `unit` | string, optional | Only for `"number"`: a label such as `"pages"` or `"cards"`. |
| `target` | object, optional | The goal. See below. If missing, any recorded value counts as done. |
| `frequency` | object | How often the goal applies: `{"times": 1, "per_days": 1}` means once a day; `{"times": 3, "per_days": 7}` means three times a week; `{"times": 1, "per_days": 3}` means every 3 days. Whole numbers, `times` at least 1 and at most `per_days`, `per_days` at most 365; anything else is read as every day. Changed later with `habit_changed`. |
| `description` | string, optional | What the habit means, in the user's words, such as what a short name stands for. The app shows it in the habit's form. Changed with `habit_changed` (`null` clears it). |
| `color` | string, optional | A display color, `"#RRGGBB"`. Missing or `null` means the app's accent color. |
| `archived` | boolean, optional | `true` hides the habit without deleting it. Usually set later with `habit_changed`. |

**When a habit is due.** A habit is due on a day until it has been done
`times` times in the `per_days` days ending that day; the other days are
waiting days. So "every 3 days" (1 in 3) done on Monday is not due on
Tuesday or Wednesday, and is due again on Thursday. A waiting day is
never counted as missed: the app leaves it out of "done of due" and of
percentages, and it does not break a streak. The Python package gives
`times` and `per_days` as columns of the habits table.

`target` has two fields:

| Field | Meaning |
| --- | --- |
| `kind` | `"at_least"` or `"at_most"`. |
| `value` | A number (for `"number"`), seconds (for `"duration"`), or a time of day (for `"time_of_day"`). Not used for `"yes_no"`. |

Whether a day counts as "done" is worked out by the app from the
recorded value and the target. It is never stored. So if you change a
target, past days are judged by the new target, and the raw values stay
untouched.

For `"time_of_day"` habits, the app compares times on a clock that runs
from noon to noon, so that `"00:30"` counts as later than `"23:30"`.
This only affects how the app judges a day, never the stored values.

### `habit_entry_recorded`

| Field | Type | Meaning |
| --- | --- | --- |
| `habit_id` | string | The habit. |
| `date` | date | The day this entry counts for. |
| `value` | depends on `value_type`, optional | `yes_no`: `true` or `false`. `number`: a number. `duration`: seconds. `time_of_day`: `"HH:MM"`. |
| `skipped` | boolean, optional | `true` means "skipped on purpose today" (for example a rest day). Then `value` is left out. |
| `note` | string, optional | A note for the day. |

There is **one value per habit per day**. If several entries exist for
the same habit and date, the latest one wins. To correct a value, record
it again. To clear a day back to "nothing recorded", every entry for
that habit and day is deleted with `habit_entry_deleted` (so an older
entry cannot reappear).

> **Note:** the app currently creates and shows `"yes_no"` habits only,
> marked ✓ (`value: true`) or ✗ (`value: false`). The other value types
> are part of the format for later versions and other tools.

**"No" and "nothing recorded" are different.** `value: false` means you
said you did not do it. No entry means you did not say anything. The app
may show both the same way, but the data keeps them apart, so an
analysis can tell a real "no" from a day you forgot to log.

Example: the four value types.

```json
"data":{"habit_id":"019a8e10-...-01","date":"2026-11-17","value":true}
"data":{"habit_id":"019a8e10-...-02","date":"2026-11-17","value":12}
"data":{"habit_id":"019a8e10-...-03","date":"2026-11-17","value":1500}
"data":{"habit_id":"019a8e10-...-04","date":"2026-11-17","value":"23:40"}
```


## 9. Module: exercise

`module` is `"exercise"`.

This module logs exercise sets: how many reps of an exercise you did,
or how long you held it; the steps walked each day; and optional goals
(which days of the week an exercise is planned for, and how many sets
of how many reps or seconds). It also keeps its part of a **full
day** (see below): how much exercise counts, and a daily steps goal.

### Things in this module

| Thing | Created by | `_changed` | `_deleted` / `_restored` |
| --- | --- | --- | --- |
| exercise | `exercise_created` | yes | yes |
| set | `set_recorded` | yes | yes |
| steps | `steps_recorded` | yes | yes |
| goal | `goal_recorded` | no (record again instead) | no (record one without `sets`) |
| day goal | `day_goal_recorded` | no (record again instead) | no (record one without `rule`) |
| steps goal | `steps_goal_recorded` | no (record again instead) | no (record one without `steps`) |

### `exercise_created`

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | For example `"Box squat"`. |
| `measured_in` | string | `"reps"` or `"seconds"` (for holds such as a plank): the unit of its new sets. Can be changed later with `exercise_changed`; sets and goals saved before keep their own unit (see below). |
| `description` | string, optional | Notes on form, for example. Changed with `exercise_changed` (`null` removes it). |

An exercise is the stable thing that its goals (`goal_recorded`) and
sets (`set_recorded`) refer to by its id. The three are kept apart: the
plan, what was done, and what the exercise is called can each change
without changing the others.

Deleting an exercise (`exercise_deleted`) only stops the app offering
it for logging. Its sets and goals are not deleted and stay valid data:
readers keep them (the Python package does, with the exercise's
`deleted` flag beside them), and the app still charts them.

### `set_recorded`

One set of one exercise.

| Field | Type | Meaning |
| --- | --- | --- |
| `exercise_id` | string | The exercise. |
| `date` | date | The day of the workout. |
| `set_number` | integer | 1 for the first set of this exercise that day, 2 for the next, and so on. |
| `reps` | integer, optional | Reps done (for `reps` exercises). |
| `seconds` | integer, optional | Seconds held (for `seconds` exercises). |
| `time` | string, optional | When the set was done, on the local clock, as `"HH:MM"`, if the user typed it in. Missing means the time in `recorded_at`. |
| `weight_kg` | number, optional | Added weight. Missing means body weight only. |
| `reps_in_reserve` | integer, optional | How many more reps you could have done. A common way to record effort. |
| `note` | string, optional | A note. |

A set has `reps` or `seconds`, never both: the exercise's
`measured_in` when the set was recorded. The unit is part of the field
name, as everywhere in this format, so **a set's own field is its
unit**, even if the exercise's `measured_in` was changed later. A
`set_changed` keeps the set's field. To put all exercises in one
column, take whichever is present and keep the unit beside it (the
Python package does this).

`set_number` counts the day's sets in the order logged. Deleting a set
leaves a gap (1, 2, 4); a new set is numbered after the day's highest.

### `steps_recorded`

The steps walked on one day, typed in from a watch or phone.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day. |
| `steps` | integer | How many steps. |

A day has one count: the app changes it in place (`steps_changed`)
rather than adding another. If two devices each record one for the
same day, the one recorded last counts.


### `goal_recorded`

The goal of one exercise, from a day on: how many sets of how many reps
(or seconds) a session is, and the days of the week it is planned for,
if any. For example "Saturdays, 3 sets of 20 reps", or "Monday, Wednesday
and Friday, 3 sets of 60 seconds" for a plank.

| Field | Type | Meaning |
| --- | --- | --- |
| `exercise_id` | string | The exercise. |
| `date` | date | The first day it applies to. |
| `sets` | integer, optional | How many sets, 1 to 50. Missing means "no goal" (the goal was removed). |
| `reps` | integer | The reps of each set, at least 1 (for `reps` exercises). Only with `sets`. |
| `seconds` | integer | The seconds of each set, at least 1 (for `seconds` exercises). Only with `sets`. |
| `days` | array of integers, optional | The days of the week it is planned for, as ISO 8601 numbers them: 1 is Monday, 7 is Sunday. Missing or empty means planned on no particular day: the goal still says how much a session is. Only with `sets`. |

A goal has `reps` or `seconds`, never both: like a set, its own field
is its unit, which stays right if the exercise's unit changes later.

The goal on a day is the one for that exercise with the latest `date`
on or before it; of two with the same `date`, the one recorded last. So
a new goal never changes past days: each day keeps the goal it had.

A goal is a plan, not a result. Whether a day met it is never stored;
the app works it out when it shows the day. It counts the sets that
reached the goal's reps (or seconds), in the goal's unit: "3 × 20" is
met by three sets of 20 or more, not by two sets of 30. A planned day with no sets says
nothing more than that no sets were logged.

The app records a new goal from the day it is saved; the `date` field
lets other tools (or a later version) plan ahead or backdate.

Example: squats on Saturdays, 3 sets of 20, from 5 December 2026; on no
particular day from 1 February 2027; then the goal removed from 1 March
2027.

```json
"data":{"exercise_id":"019a8e20-...","date":"2026-12-05","days":[6],"sets":3,"reps":20}
"data":{"exercise_id":"019a8e20-...","date":"2027-02-01","sets":3,"reps":20}
"data":{"exercise_id":"019a8e20-...","date":"2027-03-01"}
```

### A full day

A **full day** is one where every goal that counts that day is met:
the calorie limit (Food, `energy_target_recorded` under "Module:
body"), every habit due, the exercise rule below, the steps goal, and
the sleep goal (under "Module: sleep"). The app shows it as a thin bar
on Home. Like every goal here, it is a plan, never a result: whether a
day was full is worked out when shown and never stored, and each day is
judged by the goals in effect on it.

### `day_goal_recorded`

How much exercise a full day needs, from a day on.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The first day it applies to. |
| `rule` | string, optional | `"all_planned"`: every set planned for the day (see `goal_recorded`), each reaching its goal's reps or seconds. `"at_least"`: at least `sets` sets of any exercise that day. Missing means exercise is not part of a full day. |
| `sets` | integer | With `"at_least"` only: how many sets, 1 to 500. |

Before any is recorded, the app uses `"all_planned"`. Under it, a day
with nothing planned has no exercise goal. As with goals, the rule on a
day is the one with the latest `date` on or before it; of two with the
same `date`, the one recorded last.

Example: every planned set from 1 November 2026; at least one set a day
("no zero days") from 1 December; exercise left out from 1 January
2027.

```json
"data":{"date":"2026-11-01","rule":"all_planned"}
"data":{"date":"2026-12-01","rule":"at_least","sets":1}
"data":{"date":"2027-01-01"}
```

### `steps_goal_recorded`

The daily steps goal, from a day on.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The first day it applies to. |
| `steps` | integer, optional | Steps a day, 1 to 200,000. Missing means "no goal" (the goal was removed). |

The goal on a day is the one with the latest `date` on or before it; of
two with the same `date`, the one recorded last. A day without steps
logged has not met it.

## 10. Module: food

`module` is `"food"`.

This module is a food diary. You keep a list of foods with their
nutrition values, and log what you eat.

### Things in this module

| Thing | Kept in | Changed by | Deleted |
| --- | --- | --- | --- |
| food | a row of `tables/foods.csv` | replacing the row | `deleted` set to `true` |
| food entry | `food_entry_recorded` | `food_entry_changed` | `food_entry_deleted` / `_restored` |
| day mark | `diary_day_marked` | marking again | no |

### `tables/foods.csv`

The food list, one row per food (see "Object tables" for the rules
every table follows):

| Column | Meaning |
| --- | --- |
| `food_id` | The food's id. `food_entry_recorded` refers to it. |
| `name` | For example `Rolled oats`. |
| `measured_in` | `g` for grams or `ml` for milliliters. |
| `serving_unit`, `serving_count`, `serving_amount` | The label's serving size, such as 9 `chips` weighing 28 (g): see `serving` below. Empty when the label gives none. |
| `<nutrient>_per_100` | One column per nutrient (the field names under "Nutrients"), per 100 g or 100 ml, such as `proteins_g_per_100`. Empty when the label does not give it. |
| `ingredients` | The ingredients, as written on the label. |
| `deleted`, `created_at`, `updated_at`, `updated_by` | Kept by the app (see "Object tables"). |

Example (one row, shortened):

```csv
food_id,name,measured_in,serving_unit,serving_count,serving_amount,energy_kcal_per_100,proteins_g_per_100,…,ingredients,deleted,created_at,updated_at,updated_by
019c0004-…,Rolled oats,g,bowl,1,50,380,13,…,,false,2026-03-01T07:03:00.000+01:00,2026-03-01T07:03:00.000+01:00,019c0000-…
```

Before 2026-12, foods were events (`food_created`, below, with
`food_changed`, `food_deleted` and `food_restored`). The app copies any
food kept that way into the table once, and readers use such events
for any food the table lacks, so older data keeps working.

### Nutrients

Nutrient values always use these field names. The words follow the
readable style of [Open Food Facts](https://world.openfoodfacts.org/)
(`proteins`, `fiber`; Open Food Facts itself writes `proteins_100g` and
`saturated-fat_100g`), and each name ends in its unit: `_g` grams, `_mg`
milligrams, `_ug` micrograms, `_kcal` kilocalories. The unit is fixed:
values are never stored in another unit.

To say exactly which food component each field is, the table gives its
**standard codes**: the [INFOODS tagname](https://www.fao.org/infoods/infoods/standards-guidelines/food-component-identifiers-tagnames/en/)
(the FAO/UN identifiers used by food composition tables), the
[USDA FoodData Central](https://fdc.nal.usda.gov) nutrient id and its
older nutrient number, and the unit as a [UCUM](https://ucum.org) code.
Only codes checked against those sources are given; a dash means none
was confirmed. The Python package's codebook (`python/ippo/codebook.py`)
holds the same table and writes it into every export.

| Field | What | UCUM | INFOODS | USDA FDC id (number) |
| --- | --- | --- | --- | --- |
| `energy_kcal` | energy | `kcal` | `ENERC` (in kcal) | 1008 (208) |
| `proteins_g` | protein | `g` | `PROCNT` | 1003 (203) |
| `carbohydrates_g` | carbohydrate, by difference | `g` | `CHOCDF` | 1005 (205) |
| `sugars_g` | sugars, total (part of carbohydrates) | `g` | `SUGAR` | 2000 (269) |
| `added_sugars_g` | added sugars (part of carbohydrates) | `g` | – | – |
| `fiber_g` | dietary fiber, total | `g` | `FIBTG` | 1079 (291) |
| `fat_g` | fat, total | `g` | `FAT` | 1004 (204) |
| `saturated_fat_g` | saturated fatty acids (part of fat) | `g` | `FASAT` | 1258 (606) |
| `monounsaturated_fat_g` | monounsaturated fatty acids (part of fat) | `g` | `FAMS` | 1292 (645) |
| `polyunsaturated_fat_g` | polyunsaturated fatty acids (part of fat) | `g` | `FAPU` | 1293 (646) |
| `trans_fat_g` | trans fatty acids (part of fat) | `g` | `FATRN` | 1257 (605) |
| `cholesterol_mg` | cholesterol | `mg` | `CHOLE` | 1253 (601) |
| `salt_g` | salt | `g` | `NACL` (given in mg there) | – |
| `sodium_mg` | sodium | `mg` | `NA` | 1093 (307) |
| `potassium_mg` | potassium | `mg` | `K` | 1092 (306) |
| `calcium_mg` | calcium | `mg` | `CA` | 1087 (301) |
| `iron_mg` | iron | `mg` | `FE` | 1089 (303) |
| `magnesium_mg` | magnesium | `mg` | `MG` | 1090 (304) |
| `zinc_mg` | zinc | `mg` | `ZN` | 1095 (309) |
| `phosphorus_mg` | phosphorus | `mg` | `P` | 1091 (305) |
| `vitamin_a_ug` | vitamin A, as on labels | `ug` | – | 1106 (320), as RAE |
| `vitamin_c_mg` | vitamin C | `mg` | `VITC` | 1162 (401) |
| `vitamin_d_ug` | vitamin D (D2 + D3) | `ug` | `VITD` | 1114 (328) |
| `vitamin_e_mg` | vitamin E, as on labels | `mg` | `TOCPHA` | 1109 (323), alpha-tocopherol |
| `vitamin_k_ug` | vitamin K | `ug` | `VITK` (K1 + K2) | 1185 (430), phylloquinone only |
| `thiamin_mg` | thiamin | `mg` | `THIA` | 1165 (404) |
| `riboflavin_mg` | riboflavin | `mg` | `RIBF` | 1166 (405) |
| `niacin_mg` | niacin (preformed) | `mg` | `NIA` | 1167 (406) |
| `vitamin_b6_mg` | vitamin B6 | `mg` | `VITB6A` | 1175 (415) |
| `folate_ug` | folate, as on labels (usually dietary folate equivalents) | `ug` | `FOLDFE` | 1190 (435) |
| `vitamin_b12_ug` | vitamin B12 | `ug` | `VITB12` | 1178 (418) |

Labels do not always say which form of a vitamin they count, so the
codes for vitamins A, E, K and folate are the closest match, with the
difference noted.

**Salt and sodium are one measurement in two forms**: salt (sodium
chloride) is 2.5 times the sodium. Labels in the EU give salt, in the US
sodium. Labels that give only sodium get both fields when read in: the
app works out salt from sodium. An entry with only one of the two keeps
only that one in the data; readers that add up days (the app, and the
Python package's tables) first work out the missing one, so a day's
salt and sodium always agree and count every entry that gave either.

**New nutrients can be added at any time.** Any field whose name is
lower-case words joined by `_` and ending in a unit (`_g`, `_mg`, `_ug`
or `_kcal`), such as `vitamin_b5_mg`, is a nutrient, even one not in the
table above. Readers keep it rather than drop it: the app shows and adds
it up, and the Python package gives it a column of its own, empty on
days before it first appears. So a time series of a nutrient simply
starts when it was first logged.

Only `energy_kcal` is required. The others are optional.

**A missing nutrient means "not known", never zero.** A quick entry
often gives only energy. When adding up a day, keep track of whether
every entry gave the nutrient; otherwise the day's protein, for
example, looks lower than it was.

### `food_created` (earlier layout)

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | For example `"Rolled oats"`. |
| `measured_in` | string | `"g"` for grams or `"ml"` for milliliters. |
| `nutrients_per_100` | object | Nutrients per 100 g or per 100 ml, using the fields above. |
| `serving` | object, optional | The serving size from the label. See below. |
| `ingredients` | string, optional | The ingredients, as written on the label. |

`serving` describes the label's serving size, such as "9 chips (28 g)":

| Field | Type | Meaning |
| --- | --- | --- |
| `unit` | string | The name of one piece, as on the label: `"chips"`, `"slices"`, `"cup"`. |
| `count` | number | How many pieces make one serving: `9`. May be a fraction, such as `0.667` for "2/3 cup". |
| `amount` | number | How much one serving weighs, in `measured_in` units: `28`. |

```json
"serving":{"unit":"chips","count":9,"amount":28}
```

It lets amounts be entered in pieces as well as in grams. Labels often
give nutrients per serving; the app turns those into
`nutrients_per_100`, so foods are always stored the same way. See
`docs/food-labels.md` for filling a food in from a label.

### `food_entry_recorded`

One thing eaten.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day it counts for. |
| `time` | time of day, optional | When it was eaten. |
| `food_id` | string, optional | The food. Missing for a quick entry (see below). |
| `name` | string | The food's name at the time, copied. |
| `amount` | number, optional | How much, in the food's `measured_in` units. |
| `measured_in` | string, optional | `"g"` or `"ml"`, copied from the food. |
| `unit_count` | number, optional | How many pieces, if the amount was entered in the food's serving unit ("9" chips). `amount` still holds the grams. |
| `unit_name` | string, optional | The name of those pieces, such as `"chips"`, copied from the food's `serving`. |
| `nutrients` | object | The nutrients **for this amount**, worked out and copied when logged. |
| `note` | string, optional | A note. |

To move an entry logged on the wrong day, `food_entry_changed` gives it
a new `date` (and `time` if that changed too).

The nutrients are **copied into each entry**. If you later correct a
food's values, past days do not change silently. (The app may offer to
update past entries; that writes `food_entry_changed` events, so the
change is visible in the log.)

**Quick entries** have no `food_id`: you type a name and the energy
directly, for example `{"name": "Restaurant lunch", "nutrients":
{"energy_kcal": 850}}`. This is for when looking up each ingredient is
not worth it.


### `diary_day_marked`

The user's own word on whether everything eaten on a day is logged.
The app does not currently write it (a day's list is simply what was
logged, corrected later if needed), but readers keep reading it: data
written earlier keeps its meaning.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day. |
| `complete` | boolean | `true`: everything eaten that day is logged. `false`: it is not. |

The latest mark of a day counts. A day never marked has no mark, which
is not the same as `false`: it only means nobody said.

This matters for analysis: a day with half its meals logged looks like
a day of eating little. Analyses of intake should use days marked
complete, or say how they treated the others. A complete day with no
entries means nothing was eaten that day.


## 11. Module: time tracking

`module` is `"time_tracking"`.

This module records how you spend your time. You tap an activity to
start it, and starting another activity ends the previous one. So the
log is a list of **switches**, and the time blocks are worked out from
them.

### Things in this module

| Thing | Created by | `_changed` | `_deleted` / `_restored` |
| --- | --- | --- | --- |
| activity | `activity_created` | yes | yes |
| start | `activity_started` | yes | yes |
| stop | `activity_stopped` | yes | yes |

The `_changed` and `_deleted` events for starts and stops are named
`activity_start_changed`, `activity_start_deleted`, and so on.

### `activity_created`

| Field | Type | Meaning |
| --- | --- | --- |
| `name` | string | For example `"Reading"`. |
| `category` | string, optional | A group, for example `"Leisure"`, used to combine activities in charts. |
| `color` | string, optional | A display color, `"#RRGGBB"`. |

### `activity_started`

| Field | Type | Meaning |
| --- | --- | --- |
| `activity_id` | string | The activity. |
| `started_at` | timestamp | When it started. Usually the same as `recorded_at`, but you can set an earlier time ("I started ten minutes ago"). |

### `activity_stopped`

Ends the current activity without starting a new one, for example when
going to sleep (unless you track sleep as an activity).

| Field | Type | Meaning |
| --- | --- | --- |
| `stopped_at` | timestamp | When it stopped. |

### How time blocks are worked out

1. Take all starts and stops that are not deleted, with their changes
   applied.
2. Sort them by `started_at` / `stopped_at` (ties sorted by id).
3. Each start begins a block. The block ends at the next start or
   stop, whichever comes first.
4. A start with nothing after it is the **running** activity.
5. Time between a stop and the next start is **untracked**. It is never
   given to an activity.

A block that crosses midnight is one block in the data. When showing a
day, or making daily tables, it is split at midnight (local time).

Because blocks are made from switches, they can never overlap, even when
switches come from different devices.


## 12. Module: sleep

`module` is `"sleep"`.

This module records when you woke up and went to bed each day, and
naps, and keeps an optional sleep goal: in bed by a time, up by a time.

A **day** runs from waking up to going to bed. Going to bed at 01:00
still ends the day before, because you have not slept yet. So every
wake-up and bedtime has a `date`: the day it belongs to, which for a
bedtime after midnight is the calendar day before the timestamp. The
sleep *before* a day is the time from the previous day's bedtime to
that day's wake-up; it is worked out, never stored.

### Things in this module

| Thing | Created by | `_changed` | `_deleted` / `_restored` |
| --- | --- | --- | --- |
| woke up | `woke_up_recorded` | yes | yes |
| went to bed | `went_to_bed_recorded` | yes | yes |
| nap | `nap_recorded` | yes | yes |
| sleep goal | `sleep_goal_recorded` | no (record again instead) | no (record one without either time) |

### `woke_up_recorded` and `went_to_bed_recorded`

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day this belongs to (see above). |
| `at` | timestamp | When you woke up, or went to bed. |

Example: a day from 07:00 to 01:00 the next calendar day.

```json
"type":"woke_up_recorded",     "data":{"date":"2026-11-18","at":"2026-11-18T07:00:00.000+09:00"}
"type":"went_to_bed_recorded", "data":{"date":"2026-11-18","at":"2026-11-19T01:00:00.000+09:00"}
```

To change the time, `woke_up_changed` or `went_to_bed_changed` gives a
new `at`. If more than one is recorded for the same `date`, the latest
one counts.

How long you slept before 2026-11-19 is that day's `woke_up` `at` minus
2026-11-18's `went_to_bed` `at`. Exact timestamps keep this right across
midnight and daylight saving changes, and the offsets keep the local
clock times for analysis.

### `nap_recorded`

One nap.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day of the nap. |
| `started_at` | timestamp | When the nap started. |
| `ended_at` | timestamp | When it ended. Always after `started_at`. |

To change the times, `nap_changed` gives new `started_at` and
`ended_at`. To move a nap logged on the wrong day, it also gives a new
`date`.

### `sleep_goal_recorded`

The sleep goal of a full day (see "A full day" under "Module:
exercise"), from a day on: in bed by a time the night before a day, and
up by a time that morning.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The first day it applies to. |
| `bed_by` | time of day, optional | The latest bedtime, such as `"23:00"`. |
| `up_by` | time of day, optional | The latest wake-up, such as `"07:00"`. |

Without either, the goal was removed. A day meets the goal when the
bedtime of the day before (`went_to_bed_recorded`) is no later than
`bed_by`, and its wake-up no later than `up_by`, by the clock time in
their timestamps. Times compare as a day runs, from 05:00 to 05:00:
a bedtime of 00:30 is later than 23:00. A time not logged has not met
it. As with the other goals, the goal on a day is the one with the
latest `date` on or before it; of two with the same `date`, the one
recorded last.

Example: in bed by 23:00 and up by 07:00 from 1 November 2026.

```json
"type":"sleep_goal_recorded", "data":{"date":"2026-11-01","bed_by":"23:00","up_by":"07:00"}
```

### Time zones

Each timestamp keeps the offset of the place you were. Across a flight,
the bedtime and the next wake-up have different offsets, and the sleep
worked out from exact moments is real elapsed time: perhaps 2 hours
flying east, or 14 flying west. That is correct, but it is not a normal
night, so analyses usually flag or leave out such nights. Clock times
("woke up at 07:00") are best read from the local time written in the
timestamp, which is the time on the clock where you were.


## 13. Module: body

`module` is `"body"`.

This module records the body measurements that work out the basal
metabolic rate (BMR), and the daily energy limit. The food screens
use them: the limit, and the daily reference amounts of nutrients.

### Things in this module

| Thing | Created by | `_changed` | `_deleted` / `_restored` |
| --- | --- | --- | --- |
| weight | `weight_recorded` | yes | yes |
| nutrient goal | `nutrient_target_recorded` | no (set again instead) | no |

### `profile_recorded`

Facts that rarely change. Each field an event has replaces the value
before it; a missing field keeps the earlier value.

| Field | Type | Meaning |
| --- | --- | --- |
| `sex` | string, optional | `"female"` or `"male"`; the BMR formula differs. |
| `birth_year` | integer, optional | The year of birth, for the age. |
| `height_cm` | number, optional | Height in centimeters. |

### `weight_recorded`

One weighing. A day has one: the app changes it in place
(`weight_changed`).

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The day. |
| `weight_kg` | number | Weight in kilograms. |

### `energy_target_recorded`

The daily energy limit, from a day on.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The first day it applies to. |
| `energy_kcal` | number, optional | The most kilocalories a day. Missing means "no limit" (the limit was removed). |

The limit on a day is the one with the latest `date` on or before it;
of two with the same `date`, the one recorded last. So a new limit
never changes past days.

### `nutrient_target_recorded`

The user's own amount a day of one nutrient, from a day on, in place of
the reference amount the app otherwise compares against.

| Field | Type | Meaning |
| --- | --- | --- |
| `date` | date | The first day it applies to. |
| `nutrient` | string | The nutrient's field name (see "Nutrients"), such as `"fat_g"`. |
| `amount` | number, optional | The amount a day, in the nutrient's unit. Missing means the goal was removed: the reference amount applies again. |
| `kind` | string | `"at_most"` (a limit: more is going over, as for fat or salt) or `"at_least"` (a minimum: more is fine, as for protein or fiber). |

As with the energy limit, the goal on a day is the one with the latest
`date` on or before it (of two with the same `date`, the one recorded
last), so a new goal never changes past days. Goals are kept apart from
what was eaten: they say what the user aimed for, never what happened.

The app works out the BMR with the Mifflin-St Jeor equation: 10 ×
weight (kg) + 6.25 × height (cm) − 5 × age (years), plus 5 for men or
minus 161 for women. It is not stored: it follows from these fields.


## 14. Using your data elsewhere

Everything above is enough to write a reader in any language. Most
people will not need to.

**In Python**, the package in the `python/` folder of this repository
reads a data folder into pandas tables, with changes and deletions
applied and one row per day ready for charts:

```python
import ippo

data = ippo.load("/path/to/data")
daily = data.daily()
```

See `python/README.md` for every table.

**In a spreadsheet, R, or another program**, the same package writes
every table to a folder that explains itself:

```
python -m ippo export /path/to/data /path/to/export-folder
```

It holds each table as CSV, and as Apache Parquet when `pyarrow` is
installed. With them are `codebook.csv` and `datapackage.json` (a
[Frictionless Data Package](https://datapackage.org), v2), which
describe every column: its type, meaning, unit as a UCUM code, and any
standard code (INFOODS and USDA FoodData Central for nutrients, LOINC
29463-7 for body weight and 41950-7 for daily steps).

**Writing your own reader?** The folder `example-data/` holds a small
data folder with every awkward case: two devices, a sync conflict copy,
a hidden file, a cut-off line, a newer format version, an unknown
module, a backup, changes, deletions, a cleared habit day, a bedtime
after midnight, a time zone change, exercise goals that change, tie
on a date and are removed, a goal planned on no day, an exercise whose
unit changed between two sets and that was then deleted (its sets
stay), a set with a typed-in time, and full-day goals (steps, exercise
and sleep) that change and are removed, judged against a bedtime after
midnight. The app's tests
(`test/example_data_test.dart`) and the Python package's tests
(`python/tests/`) both check what a correct reader gets from it, such as
"6 h 45 min of sleep before 2 March". A reader that gets the same
answers handles the format correctly.
