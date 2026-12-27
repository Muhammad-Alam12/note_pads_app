import 'package:material_ui/material_ui.dart';

import '../utils/markdown.dart';

/// Renders the light markdown used by notes and documents.
class MarkdownView extends StatelessWidget {
  const MarkdownView(this.source, {super.key, this.onToggleCheck, this.maxBlocks});
  final String source;

  /// Called with the index (0-based, counting only checkboxes) of a tapped checkbox.
  final void Function(int lineIndex)? onToggleCheck;
  final int? maxBlocks;

  static TextSpan inline(BuildContext context, String text, TextStyle base) {
    final cs = Theme.of(context).colorScheme;
    return TextSpan(
      children: parseInline(text)
          .map(
            (s) => TextSpan(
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
                backgroundColor: s.code ? cs.surfaceContainerHighest : null,
              ),
            ),
          )
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final base = t.bodyLarge!.copyWith(height: 1.45);
    var blocks = parseMarkdown(source);
    if (maxBlocks != null && blocks.length > maxBlocks!) blocks = blocks.take(maxBlocks!).toList();
    final children = <Widget>[];
    var checks = 0;
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      Widget rich(TextStyle s) => Text.rich(inline(context, b.text, s));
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
              onTap: onToggleCheck == null ? null : () => onToggleCheck!(checkIndex),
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
                                inline(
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
