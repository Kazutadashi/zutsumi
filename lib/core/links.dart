// SPDX-License-Identifier: GPL-3.0-or-later

/// Finding web links in text the user wrote, and handing one to the
/// browser.
///
/// Zutsumi never goes online itself (it has no network permission): a link
/// is passed to the phone's browser (Android) or the desktop's default
/// one (Linux, through `xdg-open`), which opens the page.
library;

import 'dart:io';

import 'package:flutter/services.dart';

/// The channel to the Kotlin code that opens links. Its name must match
/// `LinkOpener.CHANNEL_NAME` in
/// `android/app/src/main/kotlin/org/zutsumi/zutsumi/LinkOpener.kt`.
const MethodChannel _linksChannel = MethodChannel('org.zutsumi.zutsumi/links');

/// A web link the user wrote, and the name to show for it.
typedef WebLink = ({String name, String url});

/// Matches a named link written as in Markdown: `[Back stretches](url)`,
/// the name in square brackets and the web address in round ones.
final RegExp _namedLinkPattern = RegExp(
  r'\[([^\[\]\n]+)\]\((https?://[^\s()<>"]+)\)',
);

/// Matches a web link: `http://` or `https://` and everything up to the
/// next space.
final RegExp _linkPattern = RegExp(r'https?://[^\s<>"]+');

/// The web links in [text], in order, each once: named ones written as
/// in Markdown (`[Back stretches](https://example.com/back)`) with their
/// name, and bare addresses with the address in short (see
/// [describeLink]), without a full stop, comma or closing bracket that
/// ends a sentence around it.
List<WebLink> findLinks(String text) {
  final found = <(int, WebLink)>[];
  final urls = <String>{};
  for (final match in _namedLinkPattern.allMatches(text)) {
    final url = match.group(2)!;
    if (urls.add(url)) {
      found.add((match.start, (name: match.group(1)!.trim(), url: url)));
    }
  }
  // Bare addresses: the text with every named link blanked out, so their
  // addresses are not found twice.
  final rest = text.replaceAllMapped(
    _namedLinkPattern,
    (match) => ' ' * match.group(0)!.length,
  );
  for (final match in _linkPattern.allMatches(rest)) {
    var url = match.group(0)!;
    while (url.isNotEmpty && '.,;:!?)]'.contains(url[url.length - 1])) {
      url = url.substring(0, url.length - 1);
    }
    if (urls.add(url)) {
      found.add((match.start, (name: describeLink(url), url: url)));
    }
  }
  found.sort((first, second) => first.$1.compareTo(second.$1));
  return [for (final (_, link) in found) link];
}

/// Whether [url] is a single web address (`http://` or `https://`),
/// the only kind of link that is ever opened.
bool isWebLink(String url) => _linkPattern.stringMatch(url) == url;

/// A short, readable form of [link] for a list: its site and path,
/// without `https://` or `www.`, such as `youtube.com/watch?v=abc`.
String describeLink(String link) {
  return link
      .replaceFirst(RegExp(r'^https?://'), '')
      .replaceFirst(RegExp(r'^www\.'), '');
}

/// Opens [link] in the browser. Returns false if it could not be opened
/// (no browser, or not a web link).
Future<bool> openLink(String link) async {
  if (!isWebLink(link)) {
    return false;
  }
  if (Platform.isAndroid) {
    try {
      return await _linksChannel.invokeMethod<bool>('open', link) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
  if (Platform.isLinux) {
    try {
      // The link is one argument, never read by a shell.
      final result = await Process.run('xdg-open', [link]);
      return result.exitCode == 0;
    } on ProcessException {
      return false;
    }
  }
  return false;
}
