// SPDX-License-Identifier: GPL-3.0-or-later

/// One goal of a full day, such as "under the calorie limit" or "8,000
/// steps": what each module adds to the thin bar at the top of Home.
///
/// A day is full when every goal that counts that day is met. Whether a
/// day was full is never stored: it is worked out from the data and the
/// goals each time it is shown, so changing a goal never changes the
/// data (see `docs/data-principles.md`, "Record observations, not
/// judgments").
library;

import 'package:material_ui/material_ui.dart';

/// One goal of a day, with how far along it is.
class DayGoal {
  /// Creates a goal.
  const DayGoal({
    required this.title,
    required this.icon,
    this.progress,
    this.status,
    this.editor,
  });

  /// The goal's name, such as `Steps`.
  final String title;

  /// The goal's icon, taking its size and color from the surrounding
  /// `IconTheme`.
  final Widget icon;

  /// How far along the goal is on the day, from 0 to 1 (1 is met); null
  /// when it does not count that day: no goal is set, or there is
  /// nothing to do (no habit due, no exercise planned).
  final double? progress;

  /// A few words on how far along it is, such as `6,240 of 8,000`; null
  /// for nothing to say.
  final String? status;

  /// Fields to change the goal, shown on the Day goals screen. They save
  /// by themselves, from today on. Null when the goal has nothing to set
  /// (Habits: every habit due counts).
  final Widget? editor;

  /// Whether the goal counts on the day.
  bool get counts => progress != null;

  /// Whether the goal is met on the day.
  bool get isMet => (progress ?? 0) >= 1;
}

/// Whether a day with [goals] is full: at least one goal counts, and
/// every goal that counts is met.
bool isFullDay(List<DayGoal> goals) {
  final counting = goals.where((goal) => goal.counts);
  return counting.isNotEmpty && counting.every((goal) => goal.isMet);
}

/// The progress of [done] out of [needed], from 0 to 1; more than
/// [needed] is still 1.
double progressOf(num done, num needed) =>
    needed <= 0 ? 1 : (done / needed).clamp(0, 1).toDouble();
