# SPDX-License-Identifier: GPL-3.0-or-later
"""The loaded data folder, with one method per table."""

import json

import pandas as pd

from . import activity, body, codebook, daily, exercise, food, habits, sleep
from .export import export as export_tables
from .reading import read_events
from .tables import read_table


def load(folder, now=None):
    """Loads the Zutsumi data folder at ``folder`` (the one holding
    ``events/``) and returns an :class:`ZutsumiData`.

    ``now`` is only for tests: the moment used to spot events recorded in
    the future.
    """
    events, problems, newer_count, future_count = read_events(folder, now=now)
    food_table = read_table(folder, "foods.csv")
    return ZutsumiData(events, problems, newer_count, future_count, food_table=food_table)


class ZutsumiData:
    """Everything in one data folder.

    Each table method returns a fresh pandas DataFrame, with every
    change and deletion already applied, so the result is what the app
    shows. Tables are worked out once and remembered, so calling a
    method again is quick.

    Attributes:
        events: every event, one row each, oldest first. Use it for
            anything the tables do not cover; ``data`` holds each event's
            details as a dictionary.
        problems: lines that were skipped (see :class:`zutsumi.Problem`).
        newer_version_count: events skipped because they need a newer
            version of this package.
        future_count: events recorded in the future, which usually means
            a device's clock was wrong.
        food_table: the rows of ``tables/foods.csv``, the food list (see
            :func:`zutsumi.tables.read_table`).
    """

    def __init__(self, events, problems, newer_version_count, future_count, food_table=()):
        self.events = events
        self.food_table = list(food_table)
        self.problems = problems
        self.newer_version_count = newer_version_count
        self.future_count = future_count
        self._tables = {}

    # Each method below is a thin, documented door to one table.

    def habits(self):
        """See :func:`zutsumi.habits.habits`."""
        return self._table(habits.habits)

    def habit_entries(self):
        """See :func:`zutsumi.habits.habit_entries`."""
        return self._table(habits.habit_entries)

    def habit_days(self):
        """See :func:`zutsumi.habits.habit_days`."""
        return self._table(habits.habit_days)

    def foods(self):
        """See :func:`zutsumi.food.foods`, here with the food list from
        ``tables/foods.csv``."""
        if "foods" not in self._tables:
            self._tables["foods"] = codebook.apply_types("foods", food.foods(self.events, self.food_table))
        return self._tables["foods"].copy()

    def food_entries(self):
        """See :func:`zutsumi.food.food_entries`."""
        return self._table(food.food_entries)

    def food_days(self):
        """See :func:`zutsumi.food.food_days`."""
        return self._table(food.food_days)

    def exercises(self):
        """See :func:`zutsumi.exercise.exercises`."""
        return self._table(exercise.exercises)

    def sets(self):
        """See :func:`zutsumi.exercise.sets`."""
        return self._table(exercise.sets)

    def exercise_goals(self):
        """See :func:`zutsumi.exercise.exercise_goals`."""
        return self._table(exercise.exercise_goals)

    def exercise_days(self):
        """See :func:`zutsumi.exercise.exercise_days`."""
        return self._table(exercise.exercise_days)

    def steps(self):
        """See :func:`zutsumi.exercise.steps`."""
        return self._table(exercise.steps)

    def exercise_day_goals(self):
        """See :func:`zutsumi.exercise.exercise_day_goals`."""
        return self._table(exercise.exercise_day_goals)

    def steps_goals(self):
        """See :func:`zutsumi.exercise.steps_goals`."""
        return self._table(exercise.steps_goals)

    def weights(self):
        """See :func:`zutsumi.body.weights`."""
        return self._table(body.weights)

    def profile(self):
        """See :func:`zutsumi.body.profile`."""
        return self._table(body.profile)

    def energy_targets(self):
        """See :func:`zutsumi.body.energy_targets`."""
        return self._table(body.energy_targets)

    def nutrient_targets(self):
        """See :func:`zutsumi.body.nutrient_targets`."""
        return self._table(body.nutrient_targets)

    def sleep_days(self):
        """See :func:`zutsumi.sleep.sleep_days`."""
        return self._table(sleep.sleep_days)

    def naps(self):
        """See :func:`zutsumi.sleep.naps`."""
        return self._table(sleep.naps)

    def sleep_goals(self):
        """See :func:`zutsumi.sleep.sleep_goals`."""
        return self._table(sleep.sleep_goals)

    def daily(self):
        """See :func:`zutsumi.daily.daily`."""
        return self._table(daily.daily)

    def logging_activity(self):
        """See :func:`zutsumi.activity.logging_activity`."""
        return self._table(activity.logging_activity)

    def devices(self):
        """One row per device: its latest name, how many events it wrote,
        and when its first and last events were recorded. If a device's
        ``last_seen`` is old, sync may not have caught up yet."""
        grouped = self.events.groupby("device_id")
        result = pd.DataFrame({
            "device_name": grouped["device_name"].last(),
            "events": grouped.size(),
            "first_seen_utc": grouped["recorded_utc"].min(),
            "last_seen_utc": grouped["recorded_utc"].max(),
        })
        return result.reset_index()

    def summary(self):
        """A short text overview: what was loaded, and anything odd."""
        lines = [f"{len(self.events)} events from {self.events['device_id'].nunique()} device(s)"]
        for device in self.devices().itertuples():
            last = f"{device.last_seen_utc:%Y-%m-%d %H:%M}"
            lines.append(f"  {device.device_name}: {device.events} events, last {last} UTC")
        habit_count = (~self.habits()["deleted"]).sum()
        lines.append(
            f"{habit_count} habits, {len(self.habit_entries())} habit values, "
            f"{len(self.food_entries())} food entries, {len(self.sets())} sets, "
            f"{len(self.sleep_days())} days with sleep data"
        )
        if self.problems:
            lines.append(f"{len(self.problems)} line(s) skipped because they are not valid events:")
            lines.extend(f"  {problem}" for problem in self.problems)
        if self.newer_version_count:
            lines.append(f"{self.newer_version_count} event(s) need a newer version of this package.")
        if self.future_count:
            lines.append(f"{self.future_count} event(s) are dated in the future; is a device's clock wrong?")
        return "\n".join(lines)

    def tables(self):
        """Every table, by name, as :meth:`export` writes them (the raw
        events included, with ``data`` as JSON text)."""
        tables = {name: getattr(self, name)() for name in TABLE_NAMES}
        events = self.events.copy()
        events["data"] = events["data"].map(lambda data: json.dumps(data, ensure_ascii=False))
        events = events.drop(columns=["recorded_utc", "recorded_local"])
        tables["events"] = codebook.apply_types("events", events)
        return tables

    def export(self, out_folder, parquet=None):
        """Writes every table into ``out_folder`` (created if needed), as
        CSV, as Parquet when ``pyarrow`` is installed, and with
        ``datapackage.json`` and ``codebook.csv`` describing every column.
        Returns the files written. See :mod:`zutsumi.export`.

        ``parquet``: True to require Parquet, False to skip it, None (the
        default) to write it if ``pyarrow`` is installed.
        """
        return export_tables(self.tables(), out_folder, parquet=parquet)

    def _table(self, build):
        """Builds a table once, with each column in its codebook type."""
        if build not in self._tables:
            self._tables[build] = codebook.apply_types(build.__name__, build(self.events))
        return self._tables[build].copy()


#: The tables written by :meth:`ZutsumiData.export`, besides the events.
TABLE_NAMES = [
    "habits", "habit_entries", "habit_days",
    "foods", "food_entries", "food_days",
    "exercises", "sets", "exercise_days", "exercise_goals", "steps",
    "exercise_day_goals", "steps_goals",
    "sleep_days", "naps", "sleep_goals",
    "weights", "profile", "energy_targets", "nutrient_targets",
    "daily", "logging_activity", "devices",
]
