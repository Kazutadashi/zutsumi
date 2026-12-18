// SPDX-License-Identifier: GPL-3.0-or-later

/// Small pieces still shared by screens outside the design system's
/// `lib/core/ui/`: the old spacing scale, note and problem text, and
/// the room left for the phone's navigation bar.
library;

import 'package:material_ui/material_ui.dart';

/// The spacing scale. Every gap and padding in the app is one of these.
abstract final class Spacing {
  /// Between closely related things: a label and its value.
  static const double tight = 4;

  /// Between things in one group: fields side by side, rows in a card,
  /// and between cards.
  static const double small = 8;

  /// Inside a card's edge, and between groups within a card.
  static const double medium = 12;

  /// At the screen's left and right edges.
  static const double screen = 16;
}

/// Plain, muted text for short notes, such as "No naps on this day."
class NoteText extends StatelessWidget {
  /// Creates the note.
  const NoteText(this.text, {super.key});

  /// The note.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    );
  }
}

/// Red text for a problem the user should know about or fix.
class ProblemText extends StatelessWidget {
  /// Creates the problem text.
  const ProblemText(this.text, {super.key});

  /// What is wrong.
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    );
  }
}

/// [padding] for a scrolling screen, with room added at the bottom for
/// the phone's own navigation bar. The app draws behind that bar (edge
/// to edge), so without this the last card would sit under its buttons.
/// Where a screen has no such bar (or a bottom bar of its own), it adds
/// nothing.
EdgeInsets belowNavigationBar(BuildContext context, EdgeInsets padding) {
  return padding.copyWith(
    bottom: padding.bottom + MediaQuery.paddingOf(context).bottom,
  );
}
