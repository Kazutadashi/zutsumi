# Zutsumi design guide

This guide describes how every screen in Zutsumi looks and behaves, so the
app feels like one thing and stays quick to use. Follow it for every new
screen and module. If a rule gets in the way, change it here first, then
change every screen to match.

- **Partly out of date.** The app was redesigned in December 2026:
  sections of rows over the landscape, no cards. Where this guide
  still speaks of cards, the code in `lib/core/ui/` and the screens
  built from it are the truth until this guide is rewritten.
- The building blocks are in `lib/core/ui/` (`screen_header.dart`,
  `section.dart`, `entry.dart`, `choice_tabs.dart`, `when_rows.dart`,
  `search_row.dart`), the colors, type and spacing in
  `lib/core/ui/tokens.dart`. Use them; do not style by hand.
- **The Sleep screen is the reference.** When unsure, make a screen
  look and work like Sleep.

Contents:

1. [Principles](#1-principles)
2. [Screen structure](#2-screen-structure)
3. [Fields, information and buttons](#3-fields-information-and-buttons)
4. [Where actions go](#4-where-actions-go)
5. [Lists](#5-lists)
6. [Text and wording](#6-text-and-wording)
7. [Numbers, times and units](#7-numbers-times-and-units)
8. [Icons](#8-icons)
9. [Color](#9-color)
10. [Spacing and sizes](#10-spacing-and-sizes)
11. [Feedback: saving, errors, undo](#11-feedback-saving-errors-undo)
12. [Empty, loading and problem states](#12-empty-loading-and-problem-states)
13. [Accessibility](#13-accessibility)
14. [Template for a new module screen](#14-template-for-a-new-module-screen)
15. [Checklist](#15-checklist)


## 1. Principles

1. **Logging is fast.** The everyday entry takes one or two taps on the
   module's own screen. Fields start with sensible values: last night's
   bedtime, the last set's reps, the current time.
2. **Only what is needed.** No decoration or quotes. Statistics live
   in one place, the Charts screen (section 2), not on the logging
   screens. Deeper analysis happens outside the app, on the plain data
   files.
3. **Obvious at a glance.** Anyone can tell what can be changed, what is
   only information, and what does something (see section 3).
4. **The same everywhere.** The same kind of thing looks and sits the
   same on every screen.
5. **Nothing is lost.** Deleting offers Undo. Errors are shown, never
   hidden.


## 2. Screen structure

### The app frame

- A bar along the bottom with one tab per screen: **Home**, then each
  module in `lib/modules/all_modules.dart`. Android recommends at most
  five tabs, so **Settings is not a tab**: it opens from a gear at the
  top right of Home.
- The app opens on Home. Without a data folder, every tab shows a short
  welcome with a button leading to Settings.
- Each tab keeps its state (the day shown, typed numbers) while another
  tab is open.
- On a wide window (840 dp or more: a phone or tablet on its side, the
  Linux desktop), the tabs go down the left side (`NavigationRail`), on
  a panel of its own (`surfaceContainer`), so the page starts at a clear
  edge beside it. Screens use the whole width up to 1080, so on a phone
  on its side Home's landscape runs edge to edge; past that (a desktop)
  they stay centered at a readable width.
- On a short screen (under 500 high, a phone on its side), Home's
  landscape is lower (76), so the tiles come into view.
- The app draws behind a see-through system navigation bar, so its own
  colors reach the bottom edge.

### A module screen, top to bottom

1. **Top bar** (`ScreenHeader`): see-through on the landscape's sky, with
   the module's name ("Sleep") in white on the left and its one button,
   if any, on the right; if the screen shows one day, the day row
   (`DayRow`: 📅 date Today ‹ › », a block of its own) goes under it; on
   a tab 600 or wider (measured beside the side rail) it shares the
   title's row instead, leaving more of a short screen to the page. A
   phone on its side (wider than tall, under 500 high) gets the side
   rail instead of the bottom bar, with only the open tab's label when
   it is under 420 high. The day is
   the same on every tab (kept in `AppState`). On any day but today, the
   bar has an accent border and says how far back in the accent,
   because logging to the wrong day is easy to miss; » goes straight back to today. › and » are grayed out
   on today, and nothing in the bar moves as the day changes: the day
   has a fixed width. There is no day after today: no data can be there.
2. **Sections** (`Section` in `lib/core/ui/section.dart`): a label
   in capitals, then rows (`ListRow`, entry rows, `ProblemRow`).
3. **Create buttons** in the page, just above the list they add to, in
   one row: the usual one (**+ Add food**, **+ New exercise**, **+ New
   habit**) tonal in the right half, a second one (**Quick food**)
   outlined in the left half (section 4). The module tabs have no
   floating buttons: they took too much room and covered the list.

Nothing sits outside a card except short notes or problems at the top.

### Home

Home is **information**, like a weather app: a quick glance at what
matters about the day so far. The bar at the bottom leads to the
modules; on Home, the date, the Charts and Settings icons, the goals
card, a day in the week grid, and a tile (which opens its tab) can be
pressed. Looking back at an earlier day, "Looking back" replaces the
greeting, and times since become clock times.

Behind the whole page, a landscape (`SkyHeader`) under a sky that follows the time
of day (dawn, day, dusk and night, each with its own sky and land
colors). It is not a header that ends: it is drawn behind the whole
page, scrolling with it. The page's faint grid runs on up into the sky,
the terraces stand on its lines (one 16-point cell), and below the sky
the land sinks: its lowest slab thins into the bare grid, the plateaus
draw back toward the right edge, and their colors fade toward the
page's, so the cards over them stay easy to read. At the page's foot,
under the last card, the land comes out of that shadow again: the
**open ground** (`openFoot`), the land in full, filling whatever the
screen leaves below the cards (at least a strip), so the landscape is
enjoyed at the end of the page rather than taking the top of it.
The land is a field of isometric
terraces in the flat, faceted style of the launcher icon: square blocks
stepping up in broad plateaus toward the right, running past both edges
for an open, unlimited feel, the far rows dissolving into the sky. The
plateaus' edges are made up fresh each day from the date, so Home looks
a little different every day, and the same all day long. The greeting,
the date and the icons sit on its sky, which is kept clear above the
field. The drawing itself is decoration: screen readers skip it.

The sky at the top carries only the **header**: the greeting ("Good afternoon", or "Looking back" on
an earlier day), under it the date with a small arrow (pressed, it
opens the calendar to look back; "Back to today" follows it while
looking back), and at the right the Charts and Settings icons, white.
A small warning icon joins them only when another device has not
synced for more than three days. Pressed, it says which device, since
when, and what to do: open Zutsumi there with the sync app running, or,
if it is no longer used, **No longer in use**, which stops the warning
for that device (a setting of this device only; Settings › Devices
offers **Still in use** to undo it). Its data is never touched. There is no day bar on Home: pressing a day
in the week table shows that day.

Under the header, one even stack of cards, the same gap between each,
the same side margins: first the **goals card** (`DayGoalsBar`): one ring per goal that counts that day
(the calorie limit, every habit due, the exercise, steps, sleep; see
`ZutsumiModule.dayGoals`), the goal's icon inside, filling as it gets
done and solid once met; then "3 of 5" and a chevron, so it plainly
opens something. With no goal set it says "Set day goals". Pressing it opens **Day goals**: one
card per goal with how far along it is ("6,240 of 8,000", a check once
met) and its fields, which save by themselves from today on. When
every goal that counts is met, the day is **full** and the page itself
changes, not the landscape: the card turns pale gold and says "All
done", every
accent on the page turns gold and the cards get a thin gold edge
(`fullDayTheme`). The first time a day becomes full, sparkles fly across the card, once
(not with reduced motion).
Then **one tile per module** in a grid,
two per row (one per row with large text, up to four on a wide
window), each row as tall as its tallest tile; then the **week grid** in a card
of its own; then the open ground. Everything fits on one
phone screen, so Home is a glance, not a scroll. Two notes appear only
when needed: for someone who has logged nothing yet ("Log things in
the tabs below."), and when another device has not synced for more
than a day.

The page follows the way Apple's Weather app makes numbers easy to
read: one tile per subject, every tile built the same way, and **no
number without its context**. Today's value is large; the usual is
always in a row of its own with a plain label ("Avg (7 days)"),
never left for the reader to guess.

**Anyone must understand it without asking.** Imagine someone who has
never opened the app: every label says plainly what its number is,
every picture is explained on the spot (the week grid names each
row with its unit), and nothing is shown just because it can
be. A number that needs explaining, or that does not help decide
anything today, does not belong on Home.

- **The week grid** (`WeekGrid`): a table in a plain card,
  with no title of its own (its day letters head it). The days across
  the
  top, the day shown in the accent color with a soft column behind
  it, and one row per module, named with
  its unit on the left ("Habits (%)", "Food (kcal)", "Exercises",
  "Steps (k)", "Sleep (h)"), with one short value per day, like a small
  table (`ZutsumiModule.weekRows`). A day without data shows a quiet dash.
  A module without any data yet has no row. Tapping a day shows it;
  the seven days stay put while the day shown is one of them.
- **One tile per module** (`ZutsumiModule.homeTile`, drawn by
  `HomeTileCard`). Every tile has the same four parts, in the same
  places, so tiles side by side line up:
  1. the header: the module's icon, white on a small solid accent
     disc (the tile's one spot of strong color), and its title
     in small gray capitals ("FOOD");
  2. **today's value**, large (digits large, units small and gray:
     `ValueText`), with a word after it that says what it is: "4 of 8
     done", "1267 kcal of 2000", "6,390 steps", "7 h 8 min slept";
  3. **one mark**, in a row of fixed height: one dot per habit in its
     own color; protein, carbs and fat with bars against their daily
     amounts (red past them); one thin bar of the planned sets done (or
     "Nothing planned"); last night as one bar from
     bedtime to waking up. With nothing logged, a short note takes its
     place, saying exactly what is missing ("Fell asleep not logged");
  4. **two rows** (`TileRow`), always room for both, filled from the
     bottom, so a row that comes and goes ("Awake for") never moves
     anything: a gray label at the left and its
     number at the right edge, so numbers line up down a tile and
     across a row of tiles: "Best streak 30 days", "Left today 733
     kcal" (or "Over the limit", in red), "Awake for 8 h 52 min", then
     the usual, last: "Avg (7 days)", "Avg (7 nights)".
     Never loose sentences.
- **The usual** is the 7 days before the day shown, not counting days
  with nothing logged (a day not logged is not a day without food).
  The day shown is left out: it is usually not over yet.
- Every tile must earn its place: something a person wants to know at
  a glance and can act on. Totals that mix unlike things (all reps of
  all exercises) do not; steps, a streak, calories left do. A mark
  must work with any number of things: the habits tile has one dot per
  habit (filled when done, a ring when not marked yet, a faint ring
  when marked not done, a tiny dot when not due that day), on more rows
  and smaller as habits are added, so the tile never grows.
- Facts are **never joined into one line** with "·" or commas.
- Durations ago are rounded for a glance: "25 min ago", then whole
  hours, "8 h ago". Home redraws every minute so they stay current.
- Screen readers read a tile as one item.

### Charts

Every measure over time, on one screen opened from **Charts** in the
header of Home's week grid: the week is a small chart of the days, the
charts show every day. It is not a tab: Android recommends at most
five, and Home and the modules already use them.

At its top is **Lately**, the summary before the charts themselves. It
was on Home, but made Home longer than a screen; it belongs with the
measures over time.

**Lately** (`LatelyCard`): one row per measure
(`ZutsumiModule.trendMeasures`): the average of the 7 days before the
day shown (not the day itself, which is not over: half a day would
pull every average down; so these match the tiles' "Avg (7 days)"),
your usual (the 28 days before those), and an arrow for which way it
moved, never colored, since up or down is not good or bad in itself.
Only days with something logged count, so a gap never looks like a
zero; the usual waits for 7 days of data, and a change within 5 % (1 %
for weight, which moves slowly) is shown as steady. A last line says on how many of those 35 days anything was
logged, since gaps make a week say less. It replaced a "days logged"
calendar, which looked the same every day for anyone logging daily.


The charts are meant to be read like figures in a paper, on a phone:

- **An index first, so a chart is quick to find.** Charts lists one
  card per module (in the order of `allModules`), with one row per
  chart: its name and unit, its change per week over the last 30 days,
  a small line of those days (`ChartSparkline`), and its latest 7-day
  mean, labeled. Tapping a row opens the chart on a screen of its own
  (`ChartScreen`). A module offers its charts with `ZutsumiModule.charts`,
  as `ChartSpec`s: one value per day logged, and optionally a limit, a
  recommended band or spans (bedtime to waking up). The core draws them
  all the same way (`lib/core/charts/`), so a new chart is a few lines
  in its module.
- **Any days.** A chart's screen has the usual periods (Week, Month,
  3 mo, Year, All, each ending today) and under them the days shown, as
  a button that opens a calendar to pick any first and last day, with
  ‹ › to step back and forward by as many days. › stops at today. A
  period reaching back before anything was logged starts at the first
  day logged instead.
- **The raw values faint, the running mean strong.** Dots for
  measurements (weight, best set), bars from zero for amounts (energy,
  steps). The line is the mean of the values in the 7 days ending each
  logged day (28 days once a chart spans more than four months), worked
  out only on logged days and broken across gaps as long as the window.
  A missing day is never a zero.
- **Axes like graph paper**: round numbers (1, 2, 2.5 or 5 times a power
  of ten; hours by 1, 2, 3 or 6; counts never by less than 1), light
  grid lines, dates as Mondays, months or years. Measurements zoom in
  on their values, so a change of a kilogram shows; bars start at zero,
  so a bar's length is its value.
- **Four numbers sum up the period**, labeled: Mean, SD (the sample
  standard deviation), Per week (the slope of the least-squares line,
  only with 3 values over 7 days or more), and how many values. Tapping
  or dragging across a plot reads out one day in their place.
- **Today's running totals** (food, steps, habits) are drawn fainter,
  named "Today so far", and left out of the mean and the summary, as
  on Home.
- **Every mark is in the legend**, and a band from a published source
  names it in a note under the chart (sleep: 7–9 h, Hirshkowitz et al.,
  2015).
- Accent color and theme grays only, never color alone: every mark
  differs in shape too (dot, bar, line, dashes, band).

### Daily amounts and the calorie limit

Numbers about food are shown **against what is normal for a day**, so
they mean something: a thin bar under each nutrient fills up to its
daily reference amount ("73 g of 50 g"), on the Food page and on Home.
The amounts are the EU's reference intakes for an adult (scaled to the
user's calorie limit, with protein by body weight when known); see
`lib/modules/food/daily_references.dart` for every source. They are
averages for adults, never presented as targets, until the user sets
a goal of their own: **Food goals** (the Total card's **Goals** button) has a
field per nutrient (protein, carbs, sugars, added sugars, fiber, fat,
saturated fat, salt), empty for the reference amount, shown as the
hint. A new goal counts from today. The Food page's **All nutrients**
opens every other nutrient of the day the same way.

Bars turn red past a **most** (energy, fat, saturated and trans fat,
sugars, salt, sodium, cholesterol) only; past a **least** (protein,
fiber, vitamins, minerals) they stay in the accent color, since more is
fine. Salt and sodium are the same thing in two units (salt is 2.5 ×
sodium), always shown in step, whichever one a label gave.

Every food goal is set in one place: **Food goals**, from the Total
card's **Goals**. The Day goals screen (from the bar on Home) does not
set the calorie limit itself: its Food card has a **Calorie limit** row
that opens Food goals. Its first card is **Calories**: the daily limit (empty for
none), with a line on the energy the body uses at rest and with everyday
activity to help choose it. Then the nutrients. A new limit or goal
counts from the day it is set.

The **Body and calories** screen (from Settings, and from Food goals'
**Body details**) holds sex, year of birth, height and the weight logged
over time, and from them the BMR (Mifflin-St Jeor) with the energy used
at each activity level. It shows these as information only; the limit
itself is set in Food goals.

In **All nutrients**, salt and sodium are one row: **Salt**, against its
daily amount, with the same amount as sodium written under it.

**Every formula is open.** An ⓘ on the Body screen opens "How these are
worked out" (`SourcesScreen`): each number Zutsumi works out, its formula
typeset in LaTeX, what each letter means, why that formula, and full
citations. A rule of thumb is called one.

Body measurements are shown in **metric or imperial** units (Settings,
metric by default; `units.dart`); the data is always metric. Food
amounts stay in grams and milliliters, as on labels everywhere.

### Forms (adding or changing one thing)

Every form has one layout: fields on the page (white, with their label
on the border), a small `FieldLabel` over each set of choices, and a
semibold title over a group (such as **Goal**). Save in the top bar is
the form's one filled button. A chosen option has the faint accent
wash; days of the week, where several can be picked, are filled solid
so each one reads at a glance. A stepper is one outlined box with − and + inside, the
number between them, its label above; two that belong together (Sets
and Reps per set) sit side by side.

A screen of its own, like Material's full-screen dialog: the top bar
has ✕ on the left (close without saving), the thing's name ("Nap",
"New food"), and **Save** on the right (`HeaderSaveButton`). Save stays
in reach however long the form is. Below: the fields, then any
information (such as "8 h of sleep"), then a red **Delete** button at
the very end when changing an existing thing.

Long forms are split into short cards in the order a person thinks
about the thing (for a food: name, serving size, nutrition). Fields
most people skip stay closed behind a "More …" link that opens
smoothly (`AnimatedSize`), and open by themselves when they hold
values. Number fields use the keyboard's **Next** key
(`TextInputAction.next`) to move on to the next field; only the last
field's Done acts.

Leaving a form with unsaved changes (✕, back button or back gesture)
asks "Discard changes?" first (`DiscardGuard`); a form without changes
closes at once. The ✕ calls `Navigator.maybePop`, so it goes through
the guard too.


### When a meal was eaten

The food forms have **Day** and **Eaten at** side by side
(`DayAndTimeFields`): the day it counts for, which can be changed to move
a meal logged on the wrong day, and the clock time, "Not set" if not
known.

### Changing a meal

Tapping a meal opens its entry: the amount, the **Day** and the time,
which change this meal only. A meal made from a food also has one button,
**Edit food details**, which opens the food: its name and label values,
shared by every entry of it. There is one way to change each
thing, and its name says which. A quick entry has no food behind it, so
its form changes everything.

### The nap form

Two cards: **When** (the **Day**, which can be changed to move a nap
logged on the wrong day, then **Start** and **End** side by side) and
**Length** (the length large, the nap as a bar on the waking day's clock,
06:00 to midnight, and six usual lengths as an even grid of buttons,
all in minutes so each fits one line: the chosen one filled). A length
keeps the end and moves the start, as the card says: a nap is usually
logged just after waking.

### Habit descriptions

Habit names in the grid's narrow column are often short. A habit can
have a description ("What it means" in its form), read by tapping its
name; the Habits tab stays the grid alone.

## 3. Fields, information and buttons

Every element is exactly one of these kinds, and each kind always looks
the same:

| Kind | Looks like | Use |
| --- | --- | --- |
| **Editable** | An outlined box with a label on its border | `TextField` (the theme adds the outline), `TimeField` for times, `DateTimeField` when the date matters too |
| **Information** | Plain text: a small gray label above a larger value | `InfoValue`, or `InfoRow` for several side by side; `InfoText` for long text such as paths; `HomeTileCard` on Home |
| **Note** | Plain gray text | `NoteText`, for short notes and empty states |
| **Problem** | Plain red text that says what is wrong | `ProblemText` |
| **Action** | A button: filled, text, or floating | See section 4 |

Rules:

- Information never has a border, background or chevron, so it never
  looks tappable.
- Fields that belong together sit **side by side at equal width** with a
  plain 12-pixel gap. No symbols between them: no "×", "→" or "–".
- When a time can fall on a different calendar day (going to bed after
  midnight), use a `DateTimeField`, so the date is chosen and shown
  rather than guessed.
- A field that has nothing yet shows "Not set". Saving skips it, so the
  data never holds a value nobody entered.
- **No pre-filled values.** An empty field says "Not set", never a
  guessed value (the owner's choice, 2026-12-06); its picker opens at
  the usual value (such as the usual wake-up time) instead.
- Tapping a `DateTimeField` opens the **clock** straight away and works
  out the date; its calendar button changes the date, which is rarely
  needed.
- A field's label says what goes in it ("Fell asleep", "Reps"). Add a
  unit as a suffix inside the field ("kg", "g"). Labels always sit on
  the border, so units and examples show before anything is typed.
- Mark nothing as "(optional)". When most fields are optional, the one
  that is required says so when it is missing.
- One word for one thing everywhere: Energy, Protein, Carbs, Fat.
- A setting that cannot be changed any more is shown as **information**
  with a note saying why, never as a grayed-out control.
- Choices between a few options use a `SegmentedButton` filling the
  card's width (`expandedInsets: EdgeInsets.zero`), never a dropdown, so
  every option is visible.
- A control that is not a text field (a choice, a row of colors) gets
  a small gray `FieldLabel` above it ("Background", "Primary color").
- Settings that change rarely (a device's name) are shown as
  information with an **Edit** button in the header, which opens a
  small window with the field. They do not sit on screen as open text
  fields.


## 4. Where actions go

Every tab is built the same way: a title, a labeled text action at the
top right (the module's list or a rare create: **Your foods**,
**Exercises**, **New habit**), then the day bar, then the page.

| Action | Where | Looks like | Examples |
| --- | --- | --- | --- |
| The tab's main, everyday action | In the page, above the list it adds to; with a second way to add, the two side by side, equal width | The screen's one filled button, icon and short label; the second outlined | **+ Add food** with **Quick food** |
| A rare create, or a module's list | Top right of the tab's bar | `HeaderAction` in the `ScreenHeader` | **+ New habit**, **Exercises**, **Your foods** |
| An action for one section | A row of the section | `ListRow.action` | **+ Add** (naps), **+ New** (exercise), **Goals** |
| Create something on a list screen (not a tab) | Bottom right | Extended floating button: icon and a short label | **+ New food**, **+ New exercise** |
| Change one row of a list | The whole row | `ListTile` with `onTap` | a food entry, a nap |
| Pick from a list (a chooser) | The whole row; changing the thing itself is on the next screen | `ListTile` with `onTap` | a food in "Add food" |
| Save a form screen | Right of the top bar | `HeaderSaveButton` | **Save** (New food, Nap) |
| Delete | Last section of the form | Red row: `ListRow(isDestructive: true)` | **Delete this nap** |

- Button levels: **filled** (the accent) for the one main action in
  view; **outlined** or gray for a second; the **`ActionButton`** (icon,
  label, accent tint) for every action that moves the work along from a
  bar or a header, so these are plainly buttons and the same everywhere.
  Plain text buttons only for small things (Show/Hide, Clear this day,
  dialog buttons). **No solid accent buttons on a tab**: the page's main
  action (Add food) is tinted too (`tintedButtonStyle`),
  so a button never outshouts the content. A tab's top bar button has
  the same width on every tab (`ScreenHeader`), and nothing else in the
  bar, so switching tabs moves nothing.
- **Every card header has an icon** on a small tinted square
  (`IconBadge`), and every Settings row too: a page is scanned by its
  shapes and symbols before its words. A single measure of the day
  (steps, weight) is a `MetricCard`: one row with its icon, name and a
  line of context (the goal, the last value), and the value at the
  right. It stands apart from the plain cards around it, so it is
  never missed: the card washed with the accent, its icon on a solid
  accent square, and, while empty, "Add" and a plus in the accent
  inside an accent border. A value that qualifies a row (an exercise's
  goal "3 × 50 reps") is set like a figure: a small gray label ("Goal")
  before the value in semibold, on the row's own line at the right, so
  the row stays one line tall. **No pill badges**: tinted rounded
  tags look like a web template, not an instrument.
- The day shown is one contained bar under a tab's title (`DayRow`):
  the calendar and date on the left (another day than today in the
  accent, with an accent border), the arrows grouped on the right.
- **The bottom bar is set apart** by its own surface, a hairline and a
  soft shadow, so content scrolling under it is visibly cut off.
- **Every tab has the same frame**, so switching tabs moves nothing
  but the content: the title bar's button ends at the cards' right
  edge (the theme's `actionsPadding`), the day bar sits at the same
  height, and every page uses `pagePadding`.
- A card header has **at most one** action.
- Every floating button has its own `heroTag`, and a screen with one
  leaves 96 pixels at the bottom so it never covers the last row.


## 5. Lists

**Settings** is grouped like the phone's own Settings
(`SettingsGroup`, `SettingsRow`): a small title in the accent on the
page, then one card of rows with hairlines between them. A row that
opens a screen has a chevron; an action row (Back up now) has none; a
destructive one (Clear all data) is red. No full-width buttons that
only open another screen.

- Each row has a **title** (the thing: "Cheezits", "14:00 – 14:45") and
  a **subtitle** with details: time first, then amount, side by side
  with a gap, never joined by "·". Leave out what is not known.
- **The number people scan goes on the right** (`trailing`), in one
  column: "280 kcal".
- Rows are in the order things happened.
- Numbers that only make sense side by side, such as the sets of an
  exercise, sit **in one row of equal boxes**, one per set, with the
  unit said once beside the name ("3 × 20 reps") and each box named for
  screen readers ("Set 2, reps").
- **Separate things with different kinds of elements**, not only with
  space or lines: a thing that holds its own controls (an exercise and
  its set boxes) is a block on the page's tint inside the white card;
  a plain list (meals) has hairlines; a measure is a `MetricCard`; a
  run of values is a small chart. A page made of one kind of element
  reads as one long sentence.
- **No sentences where a figure will do.** "Goal: bed 22:30, up 07:30"
  is hard to scan; show a value as a figure (a small gray label over
  the number), a mark on a chart, or leave it to the screen it belongs
  to (sleep goals are on Day goals).
- **A chart shows its numbers**: bars carry their value on top, and a
  line (the average) has a key. A chart without numbers is decoration.
- **No nested screens for details.** A thing opens at most one level
  deep (an exercise's name opens its form); a detail that needs its own
  screen to reach is left out until it is needed.
- The tracker shows **only the day's plan**: on Exercise, the
  exercises planned for that weekday ("Nothing planned for Tuesday."
  on a day without), with every other exercise waiting in "Other
  exercises" behind "Show 4" (any with sets that day stays in view, so
  nothing logged is ever hidden). Another day's exercises never show
  by themselves.. Each exercise is a row: its name (two lines if long, never cut
  short), at the right in gray its goal or unit; under the name, only when its
  description holds links, "2 links" with a link icon, small and gray; and a chevron (the row opens the exercise,
  whose screen lists those links, each opening in the browser); under
  it, then one outlined field per
  set (firm outline and bold digits once saved, faint when empty) and a
  square +. Hairlines separate exercises.
- A **builder and a tracker** are kept apart where a thing has a plan.
  The thing is an object with attributes (an exercise's name, unit,
  description and goal), edited in one form laid out as a list: a label
  column on the left, the control on the right, everything visible from
  the start, no explanatory sentences. The tab only uses it: each
  logged value is a field of its own (a set's reps), typed in directly.
  A plan shows only as a faint hint in empty fields, never as a value,
  and no button logs a fixed amount.
- Deleting a thing that has history (an exercise) removes only the
  thing, from the screens: what was logged against it stays in the
  data, analyses and charts. So Delete is always offered, with Undo.


## 6. Text and wording

- **American English** everywhere (color, gray, center, fiber,
  analyze), in the app, the docs and the code. The only exceptions are
  words read from real labels ("Fibre" on an EU label), quoted titles,
  and values already saved in people's files.
- **Sentence case** everywhere: "Went to bed", "New exercise", not "Went
  To Bed".
- **Plain, everyday words.** "Fell asleep", not "sleep onset"; "Nothing
  logged today", not "No data".
- **Buttons say what they do**, with a verb when it helps: "Save night",
  "Add", "Choose folder", "Delete this entry".
- **No instructions or explanations on screen.** Never "Tap a meal to
  change it", never a sentence explaining what a setting does. A screen
  that needs one is redesigned until the control explains itself (a
  chevron, a ripple, a field's label). Short facts are fine: "Nothing
  logged yet.", "No habits yet.", "Logged on 30 of the last 35 days".
  Confirm dialogs before destroying data still say what will happen.
- **Notes are short** and end with a full stop: "No naps on this day."
- **Problems say what to do**: "Please enter a whole number."
- **No exclamation marks, jokes or emoji.**

Text styles (from the theme's text styles):

| Use | Style |
| --- | --- |
| Home greeting | `headlineSmall` |
| Home tile values | `headlineSmall` digits, `labelLarge` gray units and note (set by `HomeTileCard` with `ValueText`) |
| Home tile lines | `bodySmall`, gray; labels above numbers `labelSmall`, gray |
| Home tile titles | `labelMedium`, sentence case, gray (set by `HomeTileCard`) |
| Home date | `titleMedium`, gray (`onSurfaceVariant`) |
| Card titles | `titleMedium` (set by `CardHeader`) |
| Information values | `titleMedium` (set by `InfoValue`) |
| Information labels | `labelMedium`, gray (set by `InfoValue`) |
| Notes | `bodyMedium`, gray (set by `NoteText`) |
| Small print (device id) | `bodySmall`, gray (`InfoText` with `isSmallPrint`) |

Weights make the hierarchy (`_withTypeScale` in `theme.dart`): big
numbers and every title are semibold (600), body text regular, small
labels medium. **No text in capitals**: labels and headings are
sentence case. Numbers of a thousand or more always have a separator
(`formatThousands`), in tiles, rows and the week grid alike.

Every style uses digits of equal width (set once in `buildTheme`), so
numbers line up in columns and values that change do not shift.


## 7. Numbers, times and units

| Kind | Format | Examples |
| --- | --- | --- |
| Times of day | 24-hour `HH:MM` | `07:00`, `23:30` |
| Durations | Hours and minutes, no zeros | `7 h 30 min`, `8 h`, `45 min` |
| Time since | Duration and "ago" | `3 h 15 min ago`, `Just now` |
| Dates in lists | `YYYY-MM-DD` | `2026-11-18` |
| Days in the day bar | `Today`, `Yesterday`, else weekday and date | `Mon 16 Nov` |
| A date and time in a field | Short date above the time | `Thu 19 Nov` / `01:00` |
| Amounts | No needless decimals, at most one | `150`, `12.5` |
| Energy | Number, space, `kcal` | `200 kcal` |
| Weights and nutrients | Number, space, unit | `5 g`, `10 kg` |
| Unknown values | An en dash | `–` |

Use `formatAmount`, `formatDuration`, `formatTimeAgo`,
`formatTimeOfDay` and `describeDay` rather than formatting by hand.
Pickers use British English, so they match: weeks start on Monday and
the clock has 24 hours.

**When a day starts.** At midnight, as on a calendar, in every
module: a snack at 01:00 is the new day's (the owner's choice,
2026-12-05; it was 05:00 before). Anything can still be moved to
another day by hand. Sleep alone has a night that runs on until 05:00
(`nightEndHour`): going to bed at 01:00 ends the day before. Use `today()` or
`currentDay(now)`, never the calendar date of `DateTime.now()`. Screens
that show a day mix in `FollowsToday`, so they move on to the new day
by themselves unless the user picked another day.


## 8. Icons

Tab icons follow Material: an **outline** while the tab is closed, the
**filled** icon on the open tab (`ZutsumiModule.buildOutlinedIcon` and
`buildIcon`). The drawn dumbbell and moon have both forms, with the
outline at Material's stroke weight, so all five tabs match. (Food's
fork and knife has no outline in Material and stays filled.)

- **Material icons that show a thing**: a fork and knife for food, a
  moon for sleep, a dumbbell for exercise.
- **No symbols, letters or emoji-like icons** (no Σ, no smileys).
- **One icon per meaning, everywhere.** Current icons:

| Meaning | Icon |
| --- | --- |
| Home | `home` (outlined when not selected) |
| Habits | `check_circle_outline` |
| Done / not done (habit grid) | `check` / `close` |
| Covered by the habit's frequency (habit grid) | a small dot in the habit's color (`CoveredMark`), on any day not done (✗ or nothing marked) where every stretch of the habit's period through it was kept: the chain held. It comes from the days around it, so a tap cannot remove it; tapping it gives ✓. "Every other day" with ✓ Monday and ✓ Wednesday covers Tuesday; with ✗ Wednesday too, the chain broke and neither is covered |
| Food, food eaten | `restaurant` |
| Food totals (energy) | `local_fire_department` |
| Your foods (a list) | `list_alt` |
| Quick food | `bolt` |
| Paste a meal | `content_paste` |
| Exercise | `DumbbellIcon`, drawn: a level dumbbell with thick plates (`ZutsumiModule.buildIcon`) |
| Sleep, a night | `MoonIcon`, drawn: a full, even crescent with a small star (`ZutsumiModule.buildIcon`) |
| A nap | `airline_seat_flat` |
| A length of time (nap form) | `timelapse` |
| Settings | `settings_outlined` (the gear on Home) |
| Add, new | `add` |
| Change one thing | `edit_outlined` |
| A time field | `schedule` |
| Data folder | `folder`, `folder_open` to choose one |
| Appearance | `palette` |
| This device | `smartphone` |
| Other devices | `devices`, `devices_other` |
| Read again | `refresh` |
| Charts | `show_chart` (the button on Home) |
| Weight | `monitor_weight_outlined` |

Card headers show their icon in the accent color. Home tiles use their
module's icon, so a glance says which tab a tile belongs to.


**One isometric world.** The whole app lives in the world of its icon
and Home header, colored as the header's cells are, from two colors
chosen in Settings (`lib/core/iso_palette.dart`); other colors change
it all, the header included:

- the **primary** color (the accent, silver by default) is the lit
  top of things: the cells' tops, and everything the accent marks
  (icons, buttons, what is chosen);
- the **secondary** color (blue by default) is their sides: the cells'
  and cards' sides, and the hue of the void, its grid and the sky.


- The page is the **void**, with a faint isometric grid on every tab
  (`IsoVoid`), the ground of the header's terraces. Every tab is in the
  same landscape as Home (`IsoBackdrop`): the sky behind its see-through
  title bar (the title white, as Home's greeting), the land rising
  behind the date and sinking down the page, from the same daily seed.
- Cards are **blocks** standing in it: their face, and a thin bottom and
  right edge 4 deep in the block colors (`IsoBlockBorder`, set for every
  `Card` in the theme; `isoBlock` for other containers such as the day
  bar and the exercise blocks), the sides in the secondary color.
  Buttons are shallower blocks (3 deep): a solid face of the primary
  (silver), sides of the secondary, like a cell of the header, so they
  never look like cards.
- The Home header's sky and terraces at each time of day come from the
  same palette.

**Sharp, never round.** The app is drawn in the isometric style of its
icon and Home header: every corner is square (`controlRadius` and
`cardRadius` are 0), and nothing is a circle. Progress fills squares,
chart points are small squares, check boxes replace switches and radio
buttons, and the color picker is a square. Icons from the icon font
keep their own shapes.

## 9. Color

1. **Silver by default**, the tops of the header's cells, with blue
   sides. The phone's system accent color (Android 12 and later) is
   one of the choices in Settings > Appearance.
   **The color picked is the color shown.** The theme uses the chosen
   color as it is, not a shade worked out from it; only a color too
   faint to read on the cards (3:1) is made just lighter or darker,
   keeping its hue (`readableOn`), and small text in it is made
   readable at 4.5:1 (`accentTextOn`). Swatches and the picker show the
   colors as chosen.
2. **One accent shade, used as a signal, never as decoration.** The
   accent is for what can be acted on or is chosen: the filled primary
   button, text actions, the open tab and the chosen option (a faint
   12 % wash with accent text), and marks that mean "yours" or "today"
   (progress, the day's column). It is never a pastel fill for buttons,
   chips or saved values: secondary buttons and saved values are a
   neutral gray (`secondaryContainer` is gray). `buildTheme` enforces
   this; never set colors by hand.
3. **Day, night, or system background** (light and dark mode). Every screen must look right in both
   light and dark mode.
4. **Red only for problems and deleting.** Use the theme's `error`
   color, never a hand-picked red.
5. **Never color alone.** Red text also says what is wrong in words.
6. **Colors users pick for their own things.** A habit can have its
   own color, used only for its name and its ✓ marks, so habits are
   easy to tell apart. Without one it uses the accent color. Such
   colors come from the same list as the accent colors, are picked
   with `ColorCircle`s, and keep their hue in light and dark mode, made
   only as much lighter or darker as it takes to read on the background
   (`Habit.displayColor`, `readableOn`): a yellow habit is a deeper
   yellow in light mode. Nothing else on the screen takes them.
8. **Soft white text in dark mode** (`darkText`, about 90 % white):
   clear on the navy without the glare of pure white; gray
   text stays gray. **True black** is an option in Settings for OLED
   screens: the background is black, cards the darkest grays.
9. **One color for the whole app.** Modules have no colors of their
   own: tab icons, tile icons, bars and badges all use the accent, and
   tiles sit on the plain card surface. The app stays calm, and the
   only other colors on screen are the ones users picked for their
   habits.
10. **Flat cards with an edge.** Cards have no shadow: in light mode
   they are white with a hairline border on a page of white with a
   faint (7 %) wash of the accent, so the app carries its color; in dark
   mode a lighter navy with a faint white border. Corners are tight, so
   the app looks precise rather than puffy: cards 8, every control
   (fields, buttons, choices, chips, badges) 6. No stadium-shaped
   pills.


## 10. Density, spacing and sizes

Zutsumi is a logging tool, so it is **compact**: more fits on a screen,
with less scrolling. Compact is about how things *look*; every tap
target still stays at least 48 × 48 (Android's accessibility
guidance).

- The theme sets dense text fields (`isDense`) padded to 48 high, and
  `VisualDensity.standard`, so every button keeps its 48 × 48 tap area
  (compact density shrank them to 40). Do not change this per screen.
- Put things that belong together **on one row** when they fit:
  a set's reps and weight; Protein, Carbs and Fat; Went to bed, Fell asleep and Woke up.
- Leave out lines that only repeat what the screen already shows (no
  "No sets yet" above empty fields that obviously take sets).

All spacing comes from the scale in `Space`
(`lib/core/ui/tokens.dart`). **Gaps inside a group are
always smaller than gaps between groups**, which is what makes the
grouping visible without extra lines or boxes.

| Name | Size | Where |
| --- | --- | --- |
| `Spacing.tight` | 4 | A label and its value; chips in a wrapped row |
| `Spacing.small` | 8 | Fields side by side; between Home tiles |
| `Spacing.medium` | 12 | Inside a card's edge; between groups inside a card; between cards |
| `Spacing.screen` | 16 | The screen's left and right edges |

Fixed sizes:

| Where | Size |
| --- | --- |
| Card header height | 36, icon 20 |
| Home tile icon | 16 |
| Smallest tap target | 48 × 48 (exception: the day grids, see [Accessibility](#13-accessibility)) |
| Room under the last card when there is a floating button | 96 |


## 11. Feedback: saving, errors, undo

- **Every tap answers at once.** Marking a habit, adding sets and
  saving a sleep day give a light haptic tick
  (`HapticFeedback.selectionClick`) straight away, before saving. It
  follows the phone's own haptics setting.
- **Changes are visible.** A mark that changes animates briefly
  (`AnimatedSwitcher`, 150 ms); sections open and close with
  `AnimatedSize` (200 ms). Keep motion short and never make meaning
  depend on it.
- **Data stays fresh.** The data folder is read again whenever the app
  comes back to the foreground, and every main screen can be pulled
  down to refresh (`RefreshIndicator`).

- **Two ways to save, and only two.** A form screen (a new food, a
  nap) has Save in its top bar; after Save the form closes and the new
  entry shows. A value logged on a tab (steps, weight, a set) is a
  field that **saves itself** when the typing is done: on Done or when
  the focus leaves (`EntryField`), never on every
  key, so half-typed numbers never reach the data. A check at the end
  of the field shows it is saved. No disabled "Saved" buttons.
- **A failed save** shows "Not saved: …" at the bottom of the screen
  (`saveOrShowError`), and nothing changes.
- **Deleting** closes the form and shows "Deleted …" with an **Undo**
  button (`showUndoMessage`). The message hides itself after five
  seconds and has an ✕ to close it at once.
- **Typed values that do not make sense** show a problem text in red
  under the field, and the Save button is disabled or refuses to save.


## 12. Empty, loading and problem states

| State | Show |
| --- | --- |
| Nothing logged yet | A note in the card: "No naps on this day.", "Nothing logged on this day." |
| Nothing exists yet (no exercises) | A note explaining the first step: "Tap \"New exercise\" to start." |
| Loading | A centered progress circle, only while the app starts |
| No data folder | A short explanation and a button leading to Settings |
| Saved data folder missing at start (a drive not connected) | Instead of the welcome: "Zutsumi cannot reach your data folder.", where it looked, that nothing is lost, **Try again** and a way to Settings |
| Data folder unreadable while open | A strip above the tabs, in the theme's `errorContainer`, on every tab: "The data folder cannot be read. Shown as last read." with **Details** (Settings). It goes once a reload succeeds |
| Unreadable data | A red line under the day bar: "2 entries in the data could not be read and are not shown." |


## 13. Accessibility

Zutsumi follows **WCAG 2.2 level AA** and Android's accessibility
guidance. `test/accessibility_test.dart` checks every main screen, in
light and dark mode with the demo data, using Flutter's guideline
checks; a new screen should be added there.

Sources:
[WCAG 2.2](https://www.w3.org/TR/WCAG22/),
[Android: make apps more accessible](https://developer.android.com/guide/topics/ui/accessibility/apps),
[Flutter accessibility testing](https://docs.flutter.dev/ui/accessibility/accessibility-testing),
[MDN mobile accessibility checklist](https://developer.mozilla.org/en-US/docs/Web/Accessibility/Guides/Mobile_accessibility_checklist).

**Touch**

- Tap targets are at least 48 × 48 (Android). Flutter's buttons are,
  with the theme's standard density; custom controls (color circles)
  are made 48 too.
- The one exception is the **day grids**: the habit grid's cells and
  the columns of Home's week. Seven days must fit across a phone, so
  a cell is about 36 wide. That still meets WCAG 2.2 AA (24 × 24,
  criterion 2.5.8), which the test checks there, and the same day can
  always be reached with the day bar's full-size buttons.

**Screen readers**

- Every icon-only button has a `tooltip`, which screen readers read out.
- Things that are read together are one item for screen readers
  (`MergeSemantics` on Home tiles); chips and habit names say what a tap
  does ("Set 1: 20 reps", "Edit habit").
- Color swatches, grid cells and other custom controls have a
  `Semantics` label ("Orange accent color", "Read 10 pages, Mon 16 Nov:
  done").

**Contrast**

- Text is at least 4.5:1 against its background (3:1 for large text),
  marks and outlines 3:1 (WCAG 1.4.3 and 1.4.11).
- Contrast comes from the theme; do not put text on hand-picked colors.
  A user's color (a habit's, the accent) is passed through
  `readableOn` with `textContrast` before it is used for text.
- White text on the landscape (Home's header) sits on a faint dark
  backing or shadow, in light mode too.
- Nothing is told by color alone: a habit's day is also filled, an
  outline or a dash, and read out by name.

**Text size**

- Text uses the theme's styles, so it follows the phone's text size.
- Every screen must fit with text 2 times as large, without anything
  cut off (the test checks 1.5 and 2): let rows wrap (`Wrap`), let
  headers grow, and shrink only small side values (`FittedBox`), never
  the main text.
- With large text, Home shows one tile per row rather than shrinking
  values.


## 14. Template for a new module screen

```dart
// The landscape and header on top, sections of rows below, with
// FollowsToday mixed into the screen's State (see the Sleep screen).
Scaffold(
  body: LandscapePage(
    headerHeight: ScreenHeader.heightFor(hasDay: true),
    header: ScreenHeader(
      title: 'Module name',
      day: shownDay,
      onDayChanged: showDay,
    ),
    body: ListenableBuilder(
      listenable: appState,
      builder: (context, _) => ListView(
        padding: belowNavigationBar(
          context,
          const EdgeInsets.only(bottom: Space.x32),
        ),
        children: [
          Section(
            label: 'Section',
            isFirst: true,
            children: [
              ListRow(name: 'Something', trailing: Text('12')),
              ListRow.action(name: 'Add something', onTap: addSomething),
            ],
          ),
        ],
      ),
    ),
  ),
);
```

Screens get a module's state with `SomeLog.of(appState)` (for example
`FoodDiary.of(appState)`), never by rebuilding it from the events
themselves: `AppState.derived` works it out once per change of the data
and shares it, which keeps every screen fast as years of data build up.

A new module also needs:

- `homeTile` (its tile on Home), and if it has them, `weekRows` (its
  rows of the week grid), `trendMeasures` (its rows of Lately),
  `charts` (its charts on the Charts screen),
  `datesLogged` (days with anything logged, for Lately's last line),
  `demoEvents` (its demo data) and
  `buildSettingsCard` (a card in Settings), from `ZutsumiModule`;
- an entry in `lib/modules/all_modules.dart`;
- its screens in `test/screens_fit_test.dart`, with long sample data.


## 15. Checklist

Before a screen is done:

- [ ] It follows the structure in section 2.
- [ ] Every element is clearly a field, information, a note, a problem
      or an action (section 3).
- [ ] Actions are where section 4 says.
- [ ] Wording, numbers and icons follow sections 6 to 8.
- [ ] It looks right in light and dark mode, with the system color and
      with a picked color.
- [ ] `test/screens_fit_test.dart` passes (narrow screen, light and dark,
      long names).
- [ ] It was looked at on a phone.
