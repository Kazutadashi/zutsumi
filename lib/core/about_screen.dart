// SPDX-License-Identifier: GPL-3.0-or-later

/// The About screen: the name, who made it, and which build this is.
library;

import 'package:material_ui/material_ui.dart';

import 'build_info.dart';
import 'dates.dart';
import 'events/event.dart';
import 'ui/screen_header.dart';
import 'ui/section.dart';
import 'ui/tokens.dart';
import 'widgets/section_card.dart' show belowNavigationBar;

/// What is shown for a build fact that was not passed in (see
/// `build_info.dart`).
const String _unknownBuild = 'Unknown (not built with tool/build.sh)';

/// Shows why the app is called Zutsumi, who made it, the version and
/// commit it was built from, the data format, and the license.
class AboutScreen extends StatelessWidget {
  /// Creates the screen.
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final type = TypeScale.of(context);
    return Scaffold(
      body: LandscapePage(
        headerHeight: ScreenHeader.heightFor(hasDay: false),
        header: const ScreenHeader(title: 'About Zutsumi', hasBack: true),
        body: ListView(
          padding: belowNavigationBar(
            context,
            const EdgeInsets.only(bottom: Space.x32),
          ),
          children: [
            Section(
              label: 'The name',
              isFirst: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.x16,
                    Space.x12,
                    Space.x16,
                    Space.x4,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ずつ積み',
                        style: type.hero.copyWith(color: palette.accent),
                      ),
                      Text(
                        'Zutsumi · "piling up, little by little"',
                        style: type.body.copyWith(color: palette.text2),
                      ),
                    ],
                  ),
                ),
                const _Prose(
                  'Made from two Japanese words: ずつ (zutsu), "little by '
                  'little", and 積み (tsumi), "piling up". Its motto:',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.x16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('千里の道も一歩から', style: type.title),
                      const SizedBox(height: Space.x4),
                      Text(
                        'Senri no michi mo ippo kara: "a journey of a '
                        'thousand miles begins with a single step."',
                        style: type.body.copyWith(
                          color: palette.text2,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
                const _Prose(
                  'Each check-off, meal, set or night you log is one small '
                  'step. Over months they add up to a record you can look '
                  'back on and learn from.',
                ),
              ],
            ),
            Section(
              label: 'This build',
              children: [
                const _Fact('Version', appVersion),
                _Fact(
                  'Commit',
                  buildCommit.isEmpty ? _unknownBuild : buildCommit,
                ),
                _Fact('Commit date', _describeCommitDate(buildCommitDate)),
                const _Fact('Data format', 'Version $currentFormatVersion'),
                _Fact(
                  'Author',
                  buildAuthor.isEmpty ? _unknownBuild : buildAuthor,
                ),
              ],
            ),
            const Section(
              label: 'Privacy',
              children: [
                _Prose(
                  'Zutsumi has no internet permission: it cannot send '
                  'anything anywhere. Your data is plain text files in the '
                  'folder you chose, and only that folder.',
                ),
              ],
            ),
            Section(
              label: 'License',
              children: [
                const _Prose(
                  'Copyright © 2026 the Zutsumi authors.\n'
                  'Zutsumi is free software under the GNU General Public '
                  'License, version 3 or later (GPL-3.0-or-later), with '
                  'additional terms (see NOTICE in the source): you may '
                  'use, study, change and share it. The name Zutsumi and '
                  'its icon are not part of the license; changed versions '
                  'use their own.',
                ),
                ListRow(
                  icon: Icons.description_outlined,
                  name: 'Licenses of the parts Zutsumi uses',
                  opens: true,
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Zutsumi',
                    applicationVersion: appVersion,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A paragraph inside a section, lined up with the rows' words.
class _Prose extends StatelessWidget {
  const _Prose(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.x16,
        vertical: Space.x12,
      ),
      child: Text(text, style: TypeScale.of(context).body),
    );
  }
}

/// The commit date for people, as the app writes dates and times
/// (`Fri 20 Nov, 12:28 am`); or unknown.
String _describeCommitDate(String isoDate) {
  if (isoDate.isEmpty) {
    return _unknownBuild;
  }
  final moment = DateTime.tryParse(isoDate);
  return moment == null ? isoDate : formatDateAndTime(moment);
}

/// One fact about the build, as a row: its name on the left, the value
/// on the right, wrapping if long.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = TypeScale.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: Space.row),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.x16,
          vertical: Space.x12,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: type.body)),
            Expanded(
              flex: 3,
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: type.body.copyWith(color: Palette.of(context).text2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
