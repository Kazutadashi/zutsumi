<div align="center">

<img src="docs/images/app-icon.png" width="128" alt="">

# Zutsumi

**Keep track of your habits, food, exercise and sleep<br>
in one calm, private app.**

Free and open source, for Android and Linux.
No account, no ads, and it never goes online.

<table>
  <tr>
    <td align="center" width="33%">
      <img src="docs/images/tour.gif" width="250" alt="A tour of Zutsumi: picking another day in Home's week, stepping between days on Habits, the list of your foods, an exercise, the night before on Sleep, and the charts."><br>
      <b>A quick tour</b>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/logging.gif" width="250" alt="Logging in Zutsumi: ticking a habit, adding a food, typing in an exercise set and looking at last night's sleep, which completes the day's goals and turns Home gold."><br>
      <b>Logging a day</b>
    </td>
    <td align="center" width="33%">
      <img src="docs/images/details.gif" width="250" alt="Zutsumi in detail: the day's goals, the charts, a weight chart over a month, yesterday's every nutrient, and the primary and secondary colors in Settings recoloring the landscape."><br>
      <b>Charts and details</b>
    </td>
  </tr>
</table>

<sub>Recorded from the app itself, with its built-in example data.</sub>

</div>

**Zutsumi** is a simple, private app for the everyday things that shape
your health: your habits, what you eat, your workouts and your sleep.
Logging takes a moment. Over weeks and months, Zutsumi shows you the bigger
picture.

The name is made from two Japanese words: ずつ (*zutsu*), "little by
little", and 積み (*tsumi*), "piling up". Small steps, taken every day,
pile up. Its motto is the saying 千里の道も一歩から: "a journey of a
thousand miles begins with a single step."

> **Still early.** Zutsumi works, but it isn't in any app store yet, and it
> will keep changing as it grows.

## What it does

**Home** shows your day in one place: the day's goals at the top, a
small table of the past week, and a tile for each part of the app. Tap
the date to look back at any day.

**Habits.** Tick off your habits each day in a grid of the last few
weeks. Not every habit has to be daily: set one to a few times a week,
or every few days, and the days in between won't count against you.
Give each habit its own color, and a note if its name is short. Home
shows your best streak.

**Food.** Save the foods you eat often, with the numbers from their
labels. Logging a meal is then just a matter of picking the food and
the amount, in grams or in pieces like "2 slices". Eating out? A quick
entry only needs a name and the calories.

Adding a new food is quicker if you paste in its nutrition label. Take
a photo, let an AI assistant read it, and paste the answer, a line of
CSV ([here's how](docs/food-labels.md)). You can even log a whole meal at
once: send the assistant photos of the labels and how much you ate of
each, paste its reply, and Zutsumi adds any new foods to your list and
logs everything. The Food tab then shows the day's
calories, protein, carbs and fat against your limit, along with any
vitamins and minerals your labels list. You can set your own daily
goals, and log your weight there too. Your foods are kept as one
spreadsheet file, `foods.csv`, that you can open and edit anywhere.

**Exercise.** Set up the exercises you do, counted in reps or in
seconds, each with an optional goal: how many sets of how many reps,
and the days of the week you plan it (such as "Saturdays, 3 × 20"). Each
day shows just that day's plan, with a box for each planned set: type
in what you actually did, set by set. Links in an exercise's notes, such
as a video of how it's done, open in your browser; write
`[Back stretches](https://…)` to show a link by its name. Your daily steps go
here as well.

**Sleep.** Each morning, fill in last night: when you went to bed,
when you fell asleep, and when you woke up (or tap "Woke up now").
The sleep shows as a bar across the clock, next to the hours you slept
on each of the last eight nights. Naps go here too.

**Full days.** The card at the top of Home lights up each of the
day's goals as you meet it: stay under your calorie limit, do every
habit due, do your exercise, walk your steps, and go to bed and get up
on time. Tap it to see where you stand and to change the goals.
Exercise can be every planned set, or just at least one set for "no
zero days". Meet them all and Home turns gold.

**Charts** show how things change over time: your weight, calories,
protein, steps, best set for each exercise, sleep, and habits. Each
chart plots your daily numbers with a running average, and tells you how
much they vary and which way they're heading. Look at the last week,
month or year, or pick any dates you like. At the top, a short summary
compares your last week with the four weeks before it.

**Make it look the way you like.** Pick light or dark, with true black
for OLED screens. Use your phone's accent color or choose your own,
and switch between metric and imperial, or 24- and 12-hour time.

Want to look around first? Tap **Show example data** on the welcome
screen or in Settings, and Zutsumi fills up with six months of made-up
days. None of it is saved, and your own data comes back as soon as
you're done.

Zutsumi is completely free. There's nothing to buy and nothing locked away.

## Your data stays yours

- **It never goes online.** The Android app doesn't even ask for
  internet access, so your phone won't let it connect. There are no
  accounts, no ads and no tracking.
- **It's kept in plain files.** Your data lives in a folder you choose,
  in two files you can open, copy and keep for as long as you like: a
  log of everything you record (`events.jsonl`, one line each) and your
  food list (`foods.csv`). Zutsumi backs them up on its own, and whenever
  you tap **Back up now**.
- **It works across devices.** Point your phone and computer at the same
  folder and keep it in sync with something like
  [Syncthing](https://syncthing.net). If two devices change the files
  at the same time and the sync tool makes a conflict copy, Zutsumi merges
  it back in by itself, so nothing is lost. Settings shows when each
  device was last seen, and lets you remove an old one.
- **It's ready for analysis.** If you like digging into numbers, a small
  Python package turns your folder into tidy tables. It can also export
  them as CSV or Parquet, with every column explained, for a
  spreadsheet, pandas or R. See [`python/README.md`](python/README.md).
- **Foods to share.** [`foods/`](foods/) holds a list of foods with
  their label values, free to use for anything (CC0), in the same
  columns as the app's own food list.

## Getting Zutsumi

Zutsumi isn't in any app store yet, so for now you install it yourself.
It only takes a minute.

### On Android

1. On your phone, open this project's
   [Releases page](../../releases/latest) and download the newest file
   ending in `.apk`.
2. Open the downloaded file. Android will ask whether your browser (or
   file manager) may install apps. Allow it for this one time, then go
   back.
3. Tap **Install**, then **Open**.

The first time Zutsumi opens, it asks where to keep your data: pick or
create a folder, such as `Documents/Zutsumi`. Or tap **Show example data**
to look around first.

To update, download the newer `.apk` and install it the same way. Your
data stays where it is.

> **Please read before installing.** An `.apk` from outside an app
> store skips the store's checks, so only download Zutsumi from this
> project's Releases page, never from a copy somewhere else. Every
> release is signed with the same key; its SHA-256 certificate
> fingerprint is
> `bf6e3b3f2af225a7b1b17d6207519ac4f7a0315b845472640c3c89e5d2dbdf38`.
> An app such as AppVerifier, or `apksigner verify --print-certs`,
> shows a downloaded file's fingerprint, to check it is the real one. Zutsumi is
> early software and comes with no warranty of any kind (see the
> [license](LICENSE)). It could have bugs that lose or mix up data, so
> keep a backup of your data folder. You install and use it at your own
> risk.

### On Linux

There's no ready-made download for Linux yet. You can build Zutsumi
yourself: [`docs/development-setup.md`](docs/development-setup.md)
walks you through it step by step.

It's also on its way to [F-Droid](https://f-droid.org), which will make
installing and updating as easy as any other app.

## For developers

Zutsumi is built with Flutter. The code is written to be easy to read,
easy to change and easy to trust, and contributions are welcome,
especially from people just starting out.

- [`CONTRIBUTING.md`](CONTRIBUTING.md) explains how the code is written
  and what to check before opening a pull request.
- [`docs/data-principles.md`](docs/data-principles.md) and
  [`docs/data-format.md`](docs/data-format.md) describe how the data is
  recorded and stored.
- [`docs/design.md`](docs/design.md) covers how each screen looks and
  behaves.
- [`docs/permissions.md`](docs/permissions.md) and
  [`docs/dependencies.md`](docs/dependencies.md) list every permission
  and package the app uses, and why.

Each part of the app (habits, food, exercise, sleep) is its own module,
so new ones can be added to the code without touching the rest.

```bash
flutter run -d linux      # run on the Linux desktop
flutter run               # run on a connected Android phone
flutter test              # run the tests
```

## License, name and contributing

Zutsumi is free software under the GNU General Public License, version 3
or later ([`LICENSE`](LICENSE)), with a few additional terms that the
license allows ([`NOTICE`](NOTICE)):

- **The name and icon are not part of the license.** Forks are welcome,
  under the GPL, with a name and icon of their own, marked as changed
  from Zutsumi and keeping its copyright notice.
- **App stores are allowed**, for anyone, as long as the full source of
  what is shipped stays available to everyone under the same terms.

Contributions are accepted under the same terms, with a
`Signed-off-by` line in each commit; see
[`CONTRIBUTING.md`](CONTRIBUTING.md).
