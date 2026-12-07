// SPDX-License-Identifier: GPL-3.0-or-later

/// Tests for finding web links in text the user wrote.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:zutsumi/core/links.dart';

void main() {
  test('finds every web link, once, without the sentence around it', () {
    const text =
        'Form tips: https://example.com/form-guide. Video '
        '(https://video.example.org/watch?v=abc123), and again '
        'https://example.com/form-guide\nhttp://old.example.net/page';
    expect(findLinks(text), [
      'https://example.com/form-guide',
      'https://video.example.org/watch?v=abc123',
      'http://old.example.net/page',
    ]);
  });

  test('ignores text without a web address', () {
    expect(findLinks('Hands at shoulder height. www.example.com'), isEmpty);
    expect(findLinks('ftp://example.com/file'), isEmpty);
  });

  test('shows a link in short', () {
    expect(describeLink('https://www.example.com/a?b=1'), 'example.com/a?b=1');
    expect(describeLink('http://example.org'), 'example.org');
  });

  test('only web links are opened', () async {
    expect(await openLink('javascript:alert(1)'), isFalse);
    expect(await openLink('file:///etc/passwd'), isFalse);
  });
}
