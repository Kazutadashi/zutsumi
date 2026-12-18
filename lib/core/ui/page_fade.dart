// SPDX-License-Identifier: GPL-3.0-or-later

/// How one screen gives way to another: a cross-fade, nothing sliding.
/// The pages are see-through over the one landscape behind the app
/// (see `LandscapeBackdrop`), so only the content changes; the land
/// stays where it is.
library;

import 'package:material_ui/material_ui.dart';

/// The new screen fades in as the old one fades out.
class PageFadeTransitionsBuilder extends PageTransitionsBuilder {
  /// Creates the builder.
  const PageFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      // The screen underneath fades out as another opens over it, so
      // the two never show through each other for long.
      child: FadeTransition(
        opacity: ReverseAnimation(
          CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeIn),
        ),
        child: child,
      ),
    );
  }
}
