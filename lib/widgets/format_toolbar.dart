import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Undo / redo history for a text controller.
class TextHistory {
  TextHistory(this.controller) {
    _stack.add(controller.value);
    controller.addListener(_onChange);
  }
  final TextEditingController controller;
  final List<TextEditingValue> _stack = [];
  int _pos = 0;
  bool _applying = false;

  bool get canUndo => _pos > 0;
  bool get canRedo => _pos < _stack.length - 1;

  void _onChange() {
    if (_applying) return;
    if (_stack[_pos].text == controller.text) return;
    _stack.removeRange(_pos + 1, _stack.length);
    _stack.add(controller.value);
    if (_stack.length > 200) _stack.removeAt(0);
    _pos = _stack.length - 1;
  }

  void undo() => _go(_pos - 1);
  void redo() => _go(_pos + 1);

  void _go(int p) {
    if (p < 0 || p >= _stack.length) return;
    _applying = true;
    _pos = p;
    controller.value = _stack[p];
    _applying = false;
  }

  void dispose() => controller.removeListener(_onChange);
}

/// Markdown editing operations on a [TextEditingController].
class TextOps {
  TextOps(this.c);
  final TextEditingController c;

  TextSelection get _sel {
    final s = c.selection;
    if (!s.isValid) return TextSelection.collapsed(offset: c.text.length);
    return s;
  }

  /// Wraps the selection (or inserts a placeholder) with [left]/[right].
  void wrap(String left, [String? right, String placeholder = 'text']) {
    final r = right ?? left;
    final s = _sel;
    final text = c.text;
    final selected = s.textInside(text);
    // Toggle off when the selection is already wrapped.
    if (selected.isNotEmpty &&
        s.start >= left.length &&
        s.end + r.length <= text.length &&
        text.substring(s.start - left.length, s.start) == left &&
        text.substring(s.end, s.end + r.length) == r) {
      final newText = text.replaceRange(s.end, s.end + r.length, '').replaceRange(s.start - left.length, s.start, '');
      c.value = TextEditingValue(
        text: newText,
        selection: TextSelection(baseOffset: s.start - left.length, extentOffset: s.end - left.length),
      );
      return;
    }
    if (selected.length > left.length + r.length && selected.startsWith(left) && selected.endsWith(r)) {
      final un = selected.substring(left.length, selected.length - r.length);
      c.value = TextEditingValue(
        text: text.replaceRange(s.start, s.end, un),
        selection: TextSelection(baseOffset: s.start, extentOffset: s.start + un.length),
      );
      return;
    }
    final inner = selected.isEmpty ? placeholder : selected;
    final newText = text.replaceRange(s.start, s.end, '$left$inner$r');
    c.value = TextEditingValue(
      text: newText,
      selection: TextSelection(baseOffset: s.start + left.length, extentOffset: s.start + left.length + inner.length),
    );
  }

  /// Adds/removes a prefix at the start of every selected line.
  void linePrefix(String prefix, {bool numbered = false}) {
    final s = _sel;
    final text = c.text;
    final lineStart = text.lastIndexOf('\n', s.start == 0 ? 0 : s.start - 1) + 1;
    var lineEnd = text.indexOf('\n', s.end);
    if (lineEnd == -1) lineEnd = text.length;
    final lines = text.substring(lineStart, lineEnd).split('\n');
    final allHave = lines.every((l) => numbered ? RegExp(r'^\d+\. ').hasMatch(l) : l.startsWith(prefix));
    var n = 0;
    final out = lines
        .map((l) {
          if (allHave) {
            return numbered ? l.replaceFirst(RegExp(r'^\d+\. '), '') : l.substring(prefix.length);
          }
          final clean = l.replaceFirst(RegExp(r'^(#{1,3} |- \[[ xX]\] |- |\d+\. |> )'), '');
          n++;
          return numbered ? '$n. $clean' : '$prefix$clean';
        })
        .join('\n');
    final newText = text.replaceRange(lineStart, lineEnd, out);
    c.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: lineStart + out.length),
    );
  }

  void insert(String snippet) {
    final s = _sel;
    final text = c.text;
    final needsNl =
        s.start > 0 && text[s.start - 1] != '\n' && snippet.startsWith('\n') == false && snippet.contains('\n');
    final ins = needsNl ? '\n$snippet' : snippet;
    c.value = TextEditingValue(
      text: text.replaceRange(s.start, s.end, ins),
      selection: TextSelection.collapsed(offset: s.start + ins.length),
    );
  }

  /// Handles "Enter" continuing bullet/number/checkbox lists.
  /// Returns true if it changed the text.
  static bool continueList(TextEditingController c, String oldText) {
    final text = c.text;
    final sel = c.selection;
    if (!sel.isCollapsed || text.length != oldText.length + 1) return false;
    final pos = sel.start;
    if (pos == 0 || text[pos - 1] != '\n') return false;
    final prevStart = text.lastIndexOf('\n', pos - 2) + 1;
    final prev = text.substring(prevStart, pos - 1);
    final m = RegExp(r'^(\s*)(- \[[ xX]\] |- |\* |(\d+)\. )(.*)$').firstMatch(prev);
    if (m == null) return false;
    if ((m.group(4) ?? '').trim().isEmpty) {
      // Empty item: end the list.
      final newText = text.replaceRange(prevStart, pos, '');
      c.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: prevStart),
      );
      return true;
    }
    var marker = m.group(2)!;
    if (m.group(3) != null) marker = '${int.parse(m.group(3)!) + 1}. ';
    if (marker.startsWith('- [')) marker = '- [ ] ';
    final ins = '${m.group(1)}$marker';
    c.value = TextEditingValue(
      text: text.replaceRange(pos, pos, ins),
      selection: TextSelection.collapsed(offset: pos + ins.length),
    );
    return true;
  }
}

class FormatToolbar extends StatelessWidget {
  const FormatToolbar({super.key, required this.controller, this.history, this.extra = const []});
  final TextEditingController controller;
  final TextHistory? history;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) {
    final ops = TextOps(controller);
    Widget b(IconData icon, String tip, VoidCallback onTap) =>
        IconButton(icon: Icon(icon, size: 22), tooltip: tip, onPressed: onTap, visualDensity: VisualDensity.compact);
    Widget t(String label, String tip, VoidCallback onTap) => TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(minimumSize: const Size(40, 40), padding: const EdgeInsets.symmetric(horizontal: 8)),
      child: Tooltip(
        message: tip,
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              if (history != null) ...[b(Icons.undo, 'Undo', history!.undo), b(Icons.redo, 'Redo', history!.redo)],
              b(Icons.format_bold, 'Bold', () => ops.wrap('**')),
              b(Icons.format_italic, 'Italic', () => ops.wrap('*')),
              b(Icons.format_underline, 'Underline', () => ops.wrap('__')),
              b(Icons.format_strikethrough, 'Strikethrough', () => ops.wrap('~~')),
              t('H1', 'Heading 1', () => ops.linePrefix('# ')),
              t('H2', 'Heading 2', () => ops.linePrefix('## ')),
              t('H3', 'Heading 3', () => ops.linePrefix('### ')),
              b(Icons.format_list_bulleted, 'Bullet list', () => ops.linePrefix('- ')),
              b(Icons.format_list_numbered, 'Numbered list', () => ops.linePrefix('', numbered: true)),
              b(Icons.check_box_outlined, 'Checkbox', () => ops.linePrefix('- [ ] ')),
              b(Icons.format_quote, 'Quote', () => ops.linePrefix('> ')),
              b(Icons.code, 'Code', () => ops.wrap('`')),
              b(
                Icons.table_chart_outlined,
                'Insert table',
                () => ops.insert('\n| Column 1 | Column 2 | Column 3 |\n|---|---|---|\n|  |  |  |\n|  |  |  |\n'),
              ),
              b(Icons.horizontal_rule, 'Divider', () => ops.insert('\n---\n')),
              b(
                Icons.access_time,
                'Insert date & time',
                () => ops.insert(DateFormat('d MMM yyyy, h:mm a').format(DateTime.now())),
              ),
              ...extra,
            ],
          ),
        ),
      ),
    );
  }
}
