import 'package:material_ui/material_ui.dart';

import '../utils/markdown.dart' show highlightArgb, textArgb;

/// A text controller that shows markdown formatting live while typing:
/// headings get bigger, **bold** is bold, __underline__ is underlined, etc.
/// The markers stay in the text (so saving/exporting keeps working) but are
/// drawn faded and small so the note reads like formatted text.
class RichMarkdownController extends TextEditingController {
  RichMarkdownController({super.text, this.showMarkersWhileEditing = false});

  /// When true, the line with the cursor shows faded markers.
  final bool showMarkersWhileEditing;

  static final _inline = RegExp(
    r'(\*\*(.+?)\*\*)|(__(.+?)__)|(~~(.+?)~~)|(`([^`]+?)`)|(\*([^*\s][^*]*?)\*)|(==\{([a-z])\}(.+?)==)|(!!\{([a-z])\}(.+?)!!)',
  );

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = style ?? const TextStyle();
    final cs = Theme.of(context).colorScheme;
    final marker = base.copyWith(
      color: (base.color ?? cs.onSurface).withValues(alpha: 0.28),
      fontWeight: FontWeight.w400,
      fontStyle: FontStyle.normal,
      decoration: TextDecoration.none,
    );
    // Markers (**, __, #) are hidden so the note reads as clean formatted text.
    final hidden = base.copyWith(
      color: Colors.transparent,
      fontSize: 0.01,
      letterSpacing: 0,
      decoration: TextDecoration.none,
    );
    final cursor = selection.isValid ? selection.baseOffset : -1;
    final lines = text.split('\n');
    final children = <InlineSpan>[];
    var offset = 0;
    for (var i = 0; i < lines.length; i++) {
      final end = offset + lines[i].length;
      final editing = cursor >= offset && cursor <= end;
      offset = end + 1;
      _line(lines[i], base, editing && showMarkersWhileEditing ? marker : hidden, cs, children);
      if (i < lines.length - 1) children.add(TextSpan(text: '\n', style: base));
    }
    return TextSpan(style: base, children: children);
  }

  void _line(String line, TextStyle base, TextStyle marker, ColorScheme cs, List<InlineSpan> out) {
    final h = RegExp(r'^(#{1,3}) ').firstMatch(line);
    if (h != null) {
      final level = h.group(1)!.length;
      final size =
          (base.fontSize ?? 16) *
          (level == 1
              ? 1.6
              : level == 2
              ? 1.35
              : 1.15);
      final hs = base.copyWith(fontSize: size, fontWeight: FontWeight.w800, height: 1.3);
      out.add(
        TextSpan(
          text: h.group(0),
          style: marker.fontSize == 0.01 ? marker : marker.copyWith(fontSize: size * 0.7),
        ),
      );
      _inlineSpans(line.substring(h.end), hs, marker, cs, out);
      return;
    }
    final q = RegExp(r'^> ').firstMatch(line);
    if (q != null) {
      out.add(
        TextSpan(
          text: q.group(0),
          style: base.copyWith(color: cs.primary, fontWeight: FontWeight.w900),
        ),
      );
      _inlineSpans(
        line.substring(q.end),
        base.copyWith(fontStyle: FontStyle.italic, color: (base.color ?? cs.onSurface).withValues(alpha: 0.75)),
        marker,
        cs,
        out,
      );
      return;
    }
    final li = RegExp(r'^(\s*)(- \[[xX]\] )').firstMatch(line);
    if (li != null) {
      out.add(
        TextSpan(
          text: li.group(0),
          style: base.copyWith(color: cs.primary),
        ),
      );
      _inlineSpans(
        line.substring(li.end),
        base.copyWith(
          decoration: TextDecoration.lineThrough,
          color: (base.color ?? cs.onSurface).withValues(alpha: 0.5),
        ),
        marker,
        cs,
        out,
      );
      return;
    }
    final bl = RegExp(r'^(\s*)(- \[ \] |- |\* |\d+\. )').firstMatch(line);
    if (bl != null) {
      out.add(
        TextSpan(
          text: bl.group(0),
          style: base.copyWith(color: cs.primary, fontWeight: FontWeight.w800),
        ),
      );
      _inlineSpans(line.substring(bl.end), base, marker, cs, out);
      return;
    }
    _inlineSpans(line, base, marker, cs, out);
  }

  void _inlineSpans(String s, TextStyle style, TextStyle marker, ColorScheme cs, List<InlineSpan> out) {
    var last = 0;
    for (final m in _inline.allMatches(s)) {
      if (m.start > last) out.add(TextSpan(text: s.substring(last, m.start), style: style));
      late String open, inner;
      late TextStyle st;
      if (m.group(1) != null) {
        open = '**';
        inner = m.group(2)!;
        st = style.copyWith(fontWeight: FontWeight.w800);
      } else if (m.group(3) != null) {
        open = '__';
        inner = m.group(4)!;
        st = style.copyWith(decoration: TextDecoration.underline, decorationThickness: 1.6);
      } else if (m.group(5) != null) {
        open = '~~';
        inner = m.group(6)!;
        st = style.copyWith(decoration: TextDecoration.lineThrough);
      } else if (m.group(7) != null) {
        open = '`';
        inner = m.group(8)!;
        st = style.copyWith(fontFamily: 'monospace', backgroundColor: cs.onSurface.withValues(alpha: 0.08));
      } else if (m.group(9) != null) {
        open = '*';
        inner = m.group(10)!;
        st = style.copyWith(fontStyle: FontStyle.italic);
      } else if (m.group(11) != null) {
        open = '=={${m.group(12)}}';
        inner = m.group(13)!;
        st = style.copyWith(
          color: const Color(0xFF1F2B4D),
          backgroundColor: Color(highlightArgb[m.group(12)] ?? 0xFFFFE58A),
        );
      } else {
        open = '!!{${m.group(15)}}';
        inner = m.group(16)!;
        st = style.copyWith(color: Color(textArgb[m.group(15)] ?? 0xFFE03A3A));
      }
      final close = open.length > 2 ? open.substring(0, 2) : open;
      final mk = marker.fontSize == 0.01 ? marker : marker.copyWith(fontSize: (style.fontSize ?? 16) * 0.8);
      out.add(TextSpan(text: open, style: mk));
      // allow nesting, e.g. **__bold underline__**
      _inlineSpans(inner, st, marker, cs, out);
      out.add(TextSpan(text: close, style: mk));
      last = m.end;
    }
    if (last < s.length) out.add(TextSpan(text: s.substring(last), style: style));
  }
}
