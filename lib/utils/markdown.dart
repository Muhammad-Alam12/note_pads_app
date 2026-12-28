// Lightweight markdown model shared by the on-screen preview and the PDF
// exporter, so a note prints exactly the way it looks.

enum BlockKind { h1, h2, h3, paragraph, bullet, numbered, check, quote, rule, table, empty }

class MdBlock {
  MdBlock(this.kind, this.text, {this.checked = false, this.number = 0, this.rows = const []});
  final BlockKind kind;
  final String text;
  final bool checked;
  final int number;
  final List<List<String>> rows;
}

class MdSpan {
  MdSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.code = false,
    this.link = false,
    this.highlight,
    this.color,
  });
  final String text;
  final bool bold, italic, underline, strike, code;

  /// Highlighter colour key (r o y g b p) from =={y}text==, or null.
  final String? highlight;

  /// Text colour key from !!{r}text!!, or null.
  final String? color;

  /// A [[Note title]] link to another note.
  final bool link;
}

List<MdBlock> parseMarkdown(String src) {
  final lines = src.replaceAll('\r\n', '\n').split('\n');
  final out = <MdBlock>[];
  var i = 0;
  while (i < lines.length) {
    final raw = lines[i];
    final l = raw.trimRight();
    final t = l.trimLeft();
    if (t.startsWith('|') && t.endsWith('|') && t.length > 1) {
      final rows = <List<String>>[];
      while (i < lines.length) {
        final r = lines[i].trim();
        if (!(r.startsWith('|') && r.endsWith('|') && r.length > 1)) break;
        final cells = r.substring(1, r.length - 1).split('|').map((c) => c.trim()).toList();
        final isSep = cells.every((c) => RegExp(r'^:?-{2,}:?$').hasMatch(c));
        if (!isSep) rows.add(cells);
        i++;
      }
      out.add(MdBlock(BlockKind.table, '', rows: rows));
      continue;
    }
    i++;
    if (t.isEmpty) {
      out.add(MdBlock(BlockKind.empty, ''));
    } else if (t.startsWith('### ')) {
      out.add(MdBlock(BlockKind.h3, t.substring(4)));
    } else if (t.startsWith('## ')) {
      out.add(MdBlock(BlockKind.h2, t.substring(3)));
    } else if (t.startsWith('# ')) {
      out.add(MdBlock(BlockKind.h1, t.substring(2)));
    } else if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(t)) {
      out.add(MdBlock(BlockKind.rule, ''));
    } else if (RegExp(r'^[-*] \[( |x|X)\] ').hasMatch(t)) {
      out.add(MdBlock(BlockKind.check, t.substring(6), checked: t[3].toLowerCase() == 'x'));
    } else if (t.startsWith('- ') || t.startsWith('* ') || t.startsWith('• ')) {
      out.add(MdBlock(BlockKind.bullet, t.substring(2)));
    } else if (RegExp(r'^\d+[.)] ').hasMatch(t)) {
      final m = RegExp(r'^(\d+)[.)] ').firstMatch(t)!;
      out.add(MdBlock(BlockKind.numbered, t.substring(m.end), number: int.parse(m.group(1)!)));
    } else if (t.startsWith('> ')) {
      out.add(MdBlock(BlockKind.quote, t.substring(2)));
    } else {
      out.add(MdBlock(BlockKind.paragraph, l));
    }
  }
  return out;
}

/// Colour keys used by the highlighter and the text-colour pen.
const colorKeys = ['y', 'g', 'b', 'p', 'o', 'r'];
const colorNames = {'y': 'Yellow', 'g': 'Green', 'b': 'Blue', 'p': 'Pink', 'o': 'Orange', 'r': 'Red'};

/// Soft highlighter fills (ARGB).
const highlightArgb = {
  'y': 0xFFFFE58A,
  'g': 0xFFBDEBC4,
  'b': 0xFFBFDDFB,
  'p': 0xFFF8C6DC,
  'o': 0xFFFFD2A6,
  'r': 0xFFFFB8B3,
};

/// Strong text colours (ARGB), readable on paper and on dark backgrounds.
const textArgb = {'y': 0xFFC98A00, 'g': 0xFF2E9E4F, 'b': 0xFF2F7BE0, 'p': 0xFFD63B8A, 'o': 0xFFE57B14, 'r': 0xFFE03A3A};

final _colorSpan = RegExp(r'(==|!!)\{([a-z])\}(.+?)\1');

/// Removes highlight / colour markers, keeping the words.
String stripColorMarks(String s) => s.replaceAllMapped(_colorSpan, (m) => m.group(3)!);

/// Parses **bold**, *italic*, __underline__, ~~strike~~ and `code`.
List<MdSpan> parseInline(String text) {
  final spans = <MdSpan>[];
  final re = RegExp(
    r'(\*\*(.+?)\*\*)|(__(.+?)__)|(~~(.+?)~~)|(`(.+?)`)|(\*(.+?)\*)|(\[\[(.+?)\]\])|(==\{([a-z])\}(.+?)==)|(!!\{([a-z])\}(.+?)!!)',
  );
  var last = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > last) spans.add(MdSpan(text.substring(last, m.start)));
    if (m.group(2) != null) {
      spans.add(MdSpan(m.group(2)!, bold: true));
    } else if (m.group(4) != null) {
      spans.add(MdSpan(m.group(4)!, underline: true));
    } else if (m.group(6) != null) {
      spans.add(MdSpan(m.group(6)!, strike: true));
    } else if (m.group(8) != null) {
      spans.add(MdSpan(m.group(8)!, code: true));
    } else if (m.group(10) != null) {
      spans.add(MdSpan(m.group(10)!, italic: true));
    } else if (m.group(12) != null) {
      spans.add(MdSpan(m.group(12)!, link: true));
    } else if (m.group(15) != null) {
      // nested formatting inside a highlight keeps its own style
      for (final x in parseInline(m.group(15)!)) {
        spans.add(_with(x, highlight: m.group(14)));
      }
    } else if (m.group(18) != null) {
      for (final x in parseInline(m.group(18)!)) {
        spans.add(_with(x, color: m.group(17)));
      }
    }
    last = m.end;
  }
  if (last < text.length) spans.add(MdSpan(text.substring(last)));
  return spans;
}

MdSpan _with(MdSpan s, {String? highlight, String? color}) => MdSpan(
  s.text,
  bold: s.bold,
  italic: s.italic,
  underline: s.underline,
  strike: s.strike,
  code: s.code,
  link: s.link,
  highlight: highlight ?? s.highlight,
  color: color ?? s.color,
);

/// Titles of notes linked with [[Title]] in [src].
Set<String> noteLinks(String src) => RegExp(r'\[\[(.+?)\]\]').allMatches(src).map((m) => m.group(1)!.trim()).toSet();

/// Markdown stripped to readable plain text (for TXT export and sharing).
String markdownToPlain(String src) {
  final b = StringBuffer();
  for (final block in parseMarkdown(src)) {
    final t = parseInline(block.text).map((s) => s.text).join();
    switch (block.kind) {
      case BlockKind.bullet:
        b.writeln('• $t');
      case BlockKind.numbered:
        b.writeln('${block.number}. $t');
      case BlockKind.check:
        b.writeln('${block.checked ? '☑' : '☐'} $t');
      case BlockKind.rule:
        b.writeln('────────────');
      case BlockKind.table:
        for (final r in block.rows) {
          b.writeln(r.join('  |  '));
        }
      case BlockKind.empty:
        b.writeln();
      default:
        b.writeln(t);
    }
  }
  return b.toString().trimRight();
}
