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

/// Matches a web link: `http://` or `https://` and everything up to the
/// next space.
final RegExp _linkPattern = RegExp(r'https?://[^\s<>"]+');

/// The web links in [text], in order, each once, without a full stop,
/// comma or closing bracket that ends a sentence around it.
List<String> findLinks(String text) {
  final links = <String>[];
  for (final match in _linkPattern.allMatches(text)) {
    var link = match.group(0)!;
    while (link.isNotEmpty && '.,;:!?)]'.contains(link[link.length - 1])) {
      link = link.substring(0, link.length - 1);
    }
    if (!links.contains(link)) {
      links.add(link);
    }
  }
  return links;
}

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
  if (!findLinks(link).contains(link)) {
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
