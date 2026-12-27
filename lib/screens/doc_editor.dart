import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/export_service.dart';
import '../services/pdf_service.dart';
import '../services/speech_service.dart';
import '../store.dart';
import '../utils/markdown.dart';
import '../widgets/common.dart';
import '../widgets/format_toolbar.dart';
import '../widgets/rich_controller.dart';
import '../widgets/markdown_view.dart';

/// Word-processor style editor with page preview, print and export.
class DocEditor extends StatefulWidget {
  const DocEditor({super.key, required this.doc});
  final Doc doc;

  @override
  State<DocEditor> createState() => _DocEditorState();
}

class _DocEditorState extends State<DocEditor> {
  late final TextEditingController _title;
  late final RichMarkdownController _body;
  late final TextHistory _history;
  bool _page = false;
  bool _listening = false;
  String _dictBase = '';
  String _last = '';

  Doc get d => widget.doc;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: d.title);
    _body = RichMarkdownController(text: d.content);
    _last = d.content;
    _history = TextHistory(_body);
    _page = d.content.trim().isNotEmpty;
  }

  @override
  void dispose() {
    SpeechService.stop();
    _history.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _save() {
    d.title = _title.text;
    d.content = _body.text;
    context.read<AppStore>().saveDoc(d);
    setState(() {});
  }

  void _changed(String _) {
    TextOps.continueList(_body, _last);
    _last = _body.text;
    _save();
  }

  Future<void> _dictate() async {
    if (_listening) {
      await SpeechService.stop();
      setState(() => _listening = false);
      return;
    }
    _dictBase = _body.text;
    final ok = await SpeechService.listen((text, isFinal) {
      if (!mounted) return;
      final sep = _dictBase.isEmpty || _dictBase.endsWith('\n') || _dictBase.endsWith(' ') ? '' : ' ';
      _body.text = '$_dictBase$sep$text';
      _save();
      if (isFinal) setState(() => _listening = false);
    });
    if (!ok) {
      if (mounted) toast(context, 'Speech recognition is not available on this device');
      return;
    }
    setState(() {
      _listening = true;
      _page = false;
    });
  }

  void _export() {
    _save();
    final title = d.title.isEmpty ? 'Document' : d.title;
    showExportSheet(context, 'Print & export', [
      ExportOption(Icons.print, 'Print', () async => PdfService.printPdf(await PdfService.doc(d), title)),
      ExportOption(Icons.picture_as_pdf, 'PDF (A4)', () async => PdfService.sharePdf(await PdfService.doc(d), title)),
      ExportOption(
        Icons.picture_as_pdf_outlined,
        'PDF (US Letter)',
        () async => PdfService.sharePdf(await PdfService.doc(d, format: PdfPageFormat.letter), title),
      ),
      ExportOption(Icons.article, 'Word document (.doc)', () => ExportService.toWord(d.title, d.content)),
      ExportOption(Icons.text_snippet, 'Plain text (.txt)', () => ExportService.toText(d.title, d.content)),
      ExportOption(Icons.code, 'Markdown (.md)', () => ExportService.toMarkdown(d.title, d.content)),
    ]);
  }

  Future<void> _findReplace() async {
    final find = TextEditingController(), repl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Find & replace'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: find,
              decoration: const InputDecoration(labelText: 'Find'),
              autofocus: true,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: repl,
              decoration: const InputDecoration(labelText: 'Replace with'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Replace all')),
        ],
      ),
    );
    if (ok != true || find.text.isEmpty) return;
    final count = find.text.allMatches(_body.text).length;
    _body.text = _body.text.replaceAll(find.text, repl.text);
    _save();
    if (mounted) toast(context, 'Replaced $count');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final words = countWords(_body.text);
    return PopScope(
      onPopInvokedWithResult: (_, _) {
        final store = context.read<AppStore>();
        if (d.title.trim().isEmpty && d.content.trim().isEmpty) {
          store.deleteDoc(d);
        } else {
          _save();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: TextField(
            controller: _title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(hintText: 'Document title', border: InputBorder.none, filled: false),
            onChanged: (_) => _save(),
          ),
          actions: [
            IconButton(
              tooltip: _page ? 'Edit' : 'Page view',
              icon: Icon(_page ? Icons.edit : Icons.chrome_reader_mode_outlined),
              onPressed: () => setState(() => _page = !_page),
            ),
            IconButton(tooltip: 'Print & export', icon: const Icon(Icons.print_outlined), onPressed: _export),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'find') _findReplace();
                if (v == 'share') {
                  ExportService.shareText('${d.title}\n\n${markdownToPlain(d.content)}', subject: d.title);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'find', child: Text('Find & replace')),
                PopupMenuItem(value: 'share', child: Text('Share as text')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: _page
                  ? Container(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                      child: ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Container(
                            constraints: const BoxConstraints(minHeight: 560),
                            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(4),
                              boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26, offset: Offset(0, 2))],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (d.title.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Text(
                                      d.title,
                                      style: Theme.of(context).textTheme.headlineSmall
                                          ?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                MarkdownView(_body.text, collapsible: true),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        controller: _body,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.55),
                        decoration: const InputDecoration(
                          hintText: 'Start typing your document…',
                          border: InputBorder.none,
                          filled: false,
                        ),
                        onChanged: _changed,
                      ),
                    ),
            ),
            Container(
              color: cs.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Text(
                    '$words words · ${_body.text.length} chars · ~${(words / 200).ceil()} min read',
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _dictate,
                    icon: Icon(_listening ? Icons.stop_circle : Icons.mic, size: 18),
                    label: Text(_listening ? 'Stop' : 'Dictate'),
                  ),
                ],
              ),
            ),
            if (!_page) FormatToolbar(controller: _body, history: _history),
          ],
        ),
      ),
    );
  }
}
