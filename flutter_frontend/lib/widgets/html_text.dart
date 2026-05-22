import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../utils/open_url.dart';

class HtmlText extends StatelessWidget {
  final String html;
  final TextStyle? style;

  const HtmlText({super.key, required this.html, this.style});

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final spans = _parse(html, baseStyle, Theme.of(context).colorScheme.primary);
    return RichText(text: TextSpan(style: baseStyle, children: spans));
  }
}

String _decodeEntities(String s) {
  var out = s
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'");
  out = out.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final v = int.tryParse(m.group(1) ?? '');
    if (v == null) return m.group(0) ?? '';
    return String.fromCharCode(v);
  });
  return out;
}

List<InlineSpan> _parse(String html, TextStyle base, Color linkColor) {
  final src = html.replaceAll('\r\n', '\n');
  final spans = <InlineSpan>[];
  final styleStack = <TextStyle>[base];
  final linkStack = <String?>[null];

  int i = 0;
  void pushText(String t) {
    if (t.isEmpty) return;
    final text = _decodeEntities(t);
    final link = linkStack.last;
    if (link != null && link.isNotEmpty) {
      spans.add(
        TextSpan(
          text: text,
          style: styleStack.last.copyWith(color: linkColor, decoration: TextDecoration.underline),
          recognizer: TapGestureRecognizer()..onTap = () => openUrl(link),
        ),
      );
    } else {
      spans.add(TextSpan(text: text, style: styleStack.last));
    }
  }

  while (i < src.length) {
    final lt = src.indexOf('<', i);
    if (lt < 0) {
      pushText(src.substring(i));
      break;
    }
    if (lt > i) pushText(src.substring(i, lt));
    final gt = src.indexOf('>', lt + 1);
    if (gt < 0) {
      pushText(src.substring(lt));
      break;
    }
    final rawTag = src.substring(lt + 1, gt).trim();
    final tag = rawTag.toLowerCase();

    if (tag == 'br' || tag == 'br/' || tag == 'br /') {
      spans.add(const TextSpan(text: '\n'));
      i = gt + 1;
      continue;
    }
    if (tag == 'p' || tag == '/p') {
      spans.add(const TextSpan(text: '\n'));
      i = gt + 1;
      continue;
    }

    if (tag == 'b' || tag == 'strong') {
      styleStack.add(styleStack.last.copyWith(fontWeight: FontWeight.w600));
      linkStack.add(linkStack.last);
      i = gt + 1;
      continue;
    }
    if (tag == '/b' || tag == '/strong') {
      if (styleStack.length > 1) styleStack.removeLast();
      if (linkStack.length > 1) linkStack.removeLast();
      i = gt + 1;
      continue;
    }

    if (tag == 'i' || tag == 'em') {
      styleStack.add(styleStack.last.copyWith(fontStyle: FontStyle.italic));
      linkStack.add(linkStack.last);
      i = gt + 1;
      continue;
    }
    if (tag == '/i' || tag == '/em') {
      if (styleStack.length > 1) styleStack.removeLast();
      if (linkStack.length > 1) linkStack.removeLast();
      i = gt + 1;
      continue;
    }

    if (tag.startsWith('a ')) {
      final href = RegExp(r'href\s*=\s*"([^"]+)"', caseSensitive: false).firstMatch(rawTag)?.group(1) ??
          RegExp(r"href\s*=\s*'([^']+)'", caseSensitive: false).firstMatch(rawTag)?.group(1);
      styleStack.add(styleStack.last);
      linkStack.add(href);
      i = gt + 1;
      continue;
    }
    if (tag == '/a') {
      if (styleStack.length > 1) styleStack.removeLast();
      if (linkStack.length > 1) linkStack.removeLast();
      i = gt + 1;
      continue;
    }

    i = gt + 1;
  }

  return spans;
}

