// SPDX-License-Identifier: GPL-3.0-or-later

/// The app's buttons, the same on every screen: the tinted action
/// button, a form's Save in the top bar, and the red Delete.
library;

import 'package:material_ui/material_ui.dart';

import '../iso_palette.dart';
import 'iso_block_border.dart';

/// The look of every action button: a small block of the isometric
/// world, a light face with the world's blue sides (as the cells of the
/// Home header), its label in the accent. Never a solid accent block,
/// which outshouts the page (the one main action of a form, Save, is
/// that); never a gray fill, which looks disabled.
ButtonStyle tintedButtonStyle(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  final iso = IsoPalette.of(context);
  return FilledButton.styleFrom(
    backgroundColor: colors.surfaceContainerLowest,
    foregroundColor: colors.primary,
    shape: IsoBlockBorder(
      side: BorderSide(color: iso.blockBottom.withValues(alpha: 0.6)),
      depth: 3,
      sideColor: iso.blockSide,
      bottomColor: iso.blockBottom,
    ),
    textStyle: Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w600),
  );
}

/// The app's one style of button for actions that move the work along:
/// creating something (New habit, New exercise, Add), or going to a
/// list or settings that belong to the page (Your foods, Exercises,
/// Goals). An icon and a semibold label on a tinted ground, so it is
/// plainly a button, the same everywhere: in a tab's top bar and in
/// card headers.
class ActionButton extends StatelessWidget {
  /// Creates the button.
  const ActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  /// The icon before the label, such as `Icons.add`.
  final IconData icon;

  /// What it does, in a word or two.
  final String label;

  /// What to do when pressed.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: tintedButtonStyle(context).merge(
        FilledButton.styleFrom(
          // Drawn 36 high, with the full 48 to press around it.
          minimumSize: const Size(0, 36),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

/// The red "Delete …" button under a form's main button.
class DeleteButton extends StatelessWidget {
  /// Creates the button with [label], calling [onPressed] when tapped.
  const DeleteButton({super.key, required this.label, required this.onPressed});

  /// For example `Delete this entry`.
  final String label;

  /// What to do when tapped.
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: TextButton(
        onPressed: onPressed,
        child: Text(
          label,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
    );
  }
}

/// The Save button for the top bar of a form screen. Kept at the top, it
/// is always in reach, however long the form (as in Material's
/// full-screen dialogs).
class AppBarSaveButton extends StatelessWidget {
  /// Creates the button, calling [onPressed] when tapped. With
  /// [onPressed] null, it is shown disabled.
  const AppBarSaveButton({super.key, required this.onPressed});

  /// What to do when tapped.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      // A form's one main action: the filled button.
      child: FilledButton(onPressed: onPressed, child: const Text('Save')),
    );
  }
}
