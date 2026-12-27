import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:note_pads_app/widgets/format_toolbar.dart';
import 'package:note_pads_app/widgets/rich_controller.dart';

List<TextSpan> _flat(InlineSpan s) {
  final out = <TextSpan>[];
  void walk(InlineSpan x) {
    if (x is TextSpan) {
      if (x.text != null) out.add(x);
      x.children?.forEach(walk);
    }
  }

  walk(s);
  return out;
}

void main() {
  testWidgets('rich controller styles bold, underline and headings live', (t) async {
    final c = RichMarkdownController(text: '# Title\nsome **bold** and __under__');
    late TextSpan span;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            span = c.buildTextSpan(context: ctx, style: const TextStyle(fontSize: 16), withComposing: false);
            return const SizedBox();
          },
        ),
      ),
    );
    final parts = _flat(span);
    expect(parts.map((p) => p.text).join(), c.text);
    final title = parts.firstWhere((p) => p.text == 'Title');
    expect(title.style!.fontSize, greaterThan(20));
    expect(title.style!.fontWeight, FontWeight.w800);
    expect(parts.firstWhere((p) => p.text == 'bold').style!.fontWeight, FontWeight.w800);
    expect(parts.firstWhere((p) => p.text == 'under').style!.decoration, TextDecoration.underline);
  });

  test('wrap toggles bold on and off', () {
    final c = TextEditingController(text: 'hello');
    c.selection = const TextSelection(baseOffset: 0, extentOffset: 5);
    final ops = TextOps(c);
    ops.wrap('**');
    expect(c.text, '**hello**');
    ops.wrap('**');
    expect(c.text, 'hello');
  });
}
