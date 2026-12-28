import 'package:material_ui/material_ui.dart';

import '../utils/markdown.dart';

/// Renders the light markdown used by notes and documents.
class MarkdownView extends StatefulWidget {
  const MarkdownView(
    this.source, {
    super.key,
    this.onToggleCheck,
    this.maxBlocks,
    this.onLink,
    this.collapsible = false,
  });
  final String source;

  /// Called when a [[Note title]] link is tapped.
  final void Function(String title)? onLink;

  /// Tap a heading to fold / unfold its section.
  final bool collapsible;

  /// Called with the index (0-based, counting only checkboxes) of a tapped checkbox.
  final void Function(int lineIndex)? onToggleCheck;
  final int? maxBlocks;

  static InlineSpan inline(BuildContext context, String text, TextStyle base, {void Function(String)? onLink}) {
    final cs = Theme.of(context).colorScheme;
    return TextSpan(
      children: parseInline(text)
          .map<InlineSpan>(
            (s) => s.link
                ? WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: GestureDetector(
                      onTap: onLink == null ? null : () => onLink(s.text.trim()),
                      child: Text(
                        s.text,
                        style: base.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                          decoration: TextDecoration.underline,
                          decorationStyle: TextDecorationStyle.dotted,
                        ),
                      ),
                    ),
                  )
                : TextSpan(
                    text: s.text,
                    style: base.copyWith(
                      fontWeight: s.bold ? FontWeight.w700 : null,
                      fontStyle: s.italic ? FontStyle.italic : null,
                      decoration: s.underline
                          ? TextDecoration.underline
                          : s.strike
                          ? TextDecoration.lineThrough
                          : null,
                      fontFamily: s.code ? 'monospace' : null,
                      color: s.highlight != null
                          ? const Color(0xFF1F2B4D)
                          : s.color != null
                          ? Color(textArgb[s.color] ?? 0xFFE03A3A)
                          : null,
                      backgroundColor: s.highlight != null
                          ? Color(highlightArgb[s.highlight] ?? 0xFFFFE58A)
                          : s.code
                          ? cs.surfaceContainerHighest
                          : null,
                    ),
                  ),
          )
          .toList(),
    );
  }

  @override
  State<MarkdownView> createState() => _MarkdownViewState();
}

class _MarkdownViewState extends State<MarkdownView> {
  final Set<int> _folded = {};

  int _level(BlockKind k) => switch (k) {
    BlockKind.h1 => 1,
    BlockKind.h2 => 2,
    BlockKind.h3 => 3,
    _ => 0,
  };

  @override
  Widget build(BuildContext context) {
    final source = widget.source;
    final maxBlocks = widget.maxBlocks;
    final onToggleCheck = widget.onToggleCheck;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final base = t.bodyLarge!.copyWith(height: 1.45);
    var blocks = parseMarkdown(source);
    if (maxBlocks != null && blocks.length > maxBlocks) blocks = blocks.take(maxBlocks).toList();
    final children = <Widget>[];
    var checks = 0;
    var hideBelow = 0; // when > 0, skip blocks until a heading of this level or higher
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final lvl = _level(b.kind);
      if (hideBelow > 0) {
        if (lvl == 0 || lvl > hideBelow) {
          if (b.kind == BlockKind.check) checks++;
          continue;
        }
        hideBelow = 0;
      }
      Widget rich(TextStyle s) {
        final rtl = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]').hasMatch(b.text);
        final text = Text.rich(
          MarkdownView.inline(context, b.text, s, onLink: widget.onLink),
          textDirection: rtl ? TextDirection.rtl : null,
          textAlign: rtl ? TextAlign.right : null,
        );
        if (lvl == 0 || !widget.collapsible) return text;
        final folded = _folded.contains(i);
        return InkWell(
          onTap: () => setState(() => folded ? _folded.remove(i) : _folded.add(i)),
          child: Row(
            children: [
              Expanded(child: text),
              Icon(folded ? Icons.chevron_right : Icons.expand_more, size: 20, color: cs.onSurfaceVariant),
            ],
          ),
        );
      }

      if (lvl > 0 && widget.collapsible && _folded.contains(i)) hideBelow = lvl;
      switch (b.kind) {
        case BlockKind.h1:
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: rich(t.headlineSmall!.copyWith(fontWeight: FontWeight.w800, color: cs.primary)),
            ),
          );
        case BlockKind.h2:
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: rich(t.titleLarge!.copyWith(fontWeight: FontWeight.w700)),
            ),
          );
        case BlockKind.h3:
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: rich(t.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
            ),
          );
        case BlockKind.bullet:
        case BlockKind.numbered:
          children.add(
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 24, child: Text(b.kind == BlockKind.bullet ? '•' : '${b.number}.', style: base)),
                  Expanded(child: rich(base)),
                ],
              ),
            ),
          );
        case BlockKind.check:
          final checkIndex = checks++;
          children.add(
            InkWell(
              onTap: onToggleCheck == null ? null : () => onToggleCheck(checkIndex),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(b.checked ? Icons.check_box : Icons.check_box_outline_blank, size: 22, color: cs.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: rich(
                      b.checked
                          ? base.copyWith(decoration: TextDecoration.lineThrough, color: cs.onSurfaceVariant)
                          : base,
                    ),
                  ),
                ],
              ),
            ),
          );
        case BlockKind.quote:
          children.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: cs.primary, width: 3)),
              ),
              child: rich(base.copyWith(fontStyle: FontStyle.italic, color: cs.onSurfaceVariant)),
            ),
          );
        case BlockKind.rule:
          children.add(const Divider());
        case BlockKind.table:
          children.add(
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(),
                  border: TableBorder.all(color: cs.outlineVariant),
                  children: [
                    for (var r = 0; r < b.rows.length; r++)
                      TableRow(
                        decoration: r == 0 ? BoxDecoration(color: cs.primaryContainer) : null,
                        children: [
                          for (var c = 0; c < b.rows.first.length; c++)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              child: Text.rich(
                                MarkdownView.inline(
                                  context,
                                  c < b.rows[r].length ? b.rows[r][c] : '',
                                  r == 0 ? base.copyWith(fontWeight: FontWeight.w700) : base,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        case BlockKind.empty:
          children.add(const SizedBox(height: 8));
        case BlockKind.paragraph:
          children.add(rich(base));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}
