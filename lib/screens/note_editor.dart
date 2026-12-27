import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/export_service.dart';
import '../services/media_service.dart';
import '../services/pdf_service.dart';
import '../services/reminder_service.dart';
import '../services/speech_service.dart';
import '../store.dart';
import '../utils/markdown.dart';
import '../utils/format.dart';
import 'nav.dart';
import '../widgets/common.dart';
import '../widgets/format_toolbar.dart';
import '../widgets/rich_controller.dart';
import '../widgets/markdown_view.dart';

/// Editor for text notes and checklists.
class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.note});
  final Note note;

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final TextEditingController _title;
  late final RichMarkdownController _body;
  late final TextHistory _history;
  final List<TextEditingController> _items = [];
  final List<FocusNode> _itemFocus = [];
  bool _preview = false;
  bool _listening = false;
  String _dictBase = '';
  String _lastBody = '';
  late String _openedTitle, _openedBody;
  late final AppStore _st = context.read<AppStore>();

  /// Keeps the text as it was when the note was opened, if it changed.
  void _snapshot() {
    if (n.type != NoteType.text) return;
    if (_openedBody == n.body && _openedTitle == n.title) return;
    if (_openedBody.trim().isEmpty && _openedTitle.trim().isEmpty) return;
    n.versions.insert(0, NoteVersion(title: _openedTitle, body: _openedBody, at: DateTime.now()));
    if (n.versions.length > 20) n.versions.removeRange(20, n.versions.length);
    _openedTitle = n.title;
    _openedBody = n.body;
    _st.changed();
  }

  /// Opens the note named in a [[link]], offering to create it if missing.
  Future<void> _openLink(String title) async {
    _save();
    final t = title.toLowerCase();
    Note? target;
    for (final x in _st.notes) {
      if (!x.deleted && x.id != n.id && x.title.trim().toLowerCase() == t) {
        target = x;
        break;
      }
    }
    if (target == null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Create "$title"?'),
          content: const Text('No note with this title yet.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      );
      if (ok != true) return;
      target = _st.createNote(title: title);
    }
    if (mounted) await openNote(context, target);
  }

  Future<void> _insertLink() async {
    final others = _st.activeNotes.where((x) => x.id != n.id && x.title.trim().isNotEmpty).toList();
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.6),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('Link to a new note…'),
                onTap: () => Navigator.pop(ctx, '+'),
              ),
              for (final o in others)
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(o.title),
                  onTap: () => Navigator.pop(ctx, o.title),
                ),
            ],
          ),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    final title = pick == '+' ? await promptText(context, 'Note title') : pick;
    if (title == null || title.trim().isEmpty) return;
    TextOps(_body).insert('[[${title.trim()}]]');
    _save();
  }

  /// "Linked from" list: notes that link to this one.
  Widget _backlinks() {
    final me = n.title.trim().toLowerCase();
    if (me.isEmpty) return const SizedBox();
    final from = _st.activeNotes
        .where((x) => x.id != n.id && noteLinks(x.body).any((l) => l.toLowerCase() == me))
        .toList();
    if (from.isEmpty) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(
            'LINKED FROM',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          for (final x in from)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.subdirectory_arrow_right_rounded, size: 18),
              title: Text(x.title.isEmpty ? 'Untitled' : x.title),
              onTap: () => openNote(context, x),
            ),
        ],
      ),
    );
  }

  Future<void> _showVersions() async {
    _save();
    if (n.versions.isEmpty) {
      toast(context, 'No earlier versions yet. They are saved each time you edit and close a note.');
      return;
    }
    final v = await showModalBottomSheet<NoteVersion>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text('Version history')),
              for (final v in n.versions)
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: Text(dateTime(v.at)),
                  subtitle: Text(v.body.replaceAll('\n', ' '), maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => Navigator.pop(ctx, v),
                ),
            ],
          ),
        ),
      ),
    );
    if (v == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(dateTime(v.at)),
        content: SingleChildScrollView(child: MarkdownView(v.body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore this')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    n.versions.insert(0, NoteVersion(title: n.title, body: n.body, at: DateTime.now()));
    setState(() {
      _title.text = v.title;
      _body.text = v.body;
    });
    _save();
    _openedTitle = n.title;
    _openedBody = n.body;
    toast(context, 'Version restored');
  }

  Note get n => widget.note;
  AppStore get store => context.read<AppStore>();

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: n.title);
    _body = RichMarkdownController(text: n.body);
    _lastBody = n.body;
    _openedTitle = n.title;
    _openedBody = n.body;
    _st.loaded;
    _history = TextHistory(_body);
    _preview = n.type == NoteType.text && n.body.isNotEmpty;
    for (final it in n.items) {
      _addItemController(it.text);
    }
  }

  void _addItemController(String text, [int? at]) {
    final c = TextEditingController(text: text);
    final f = FocusNode();
    if (at == null) {
      _items.add(c);
      _itemFocus.add(f);
    } else {
      _items.insert(at, c);
      _itemFocus.insert(at, f);
    }
  }

  @override
  void deactivate() {
    _snapshot();
    super.deactivate();
  }

  @override
  void dispose() {
    SpeechService.stop();
    _history.dispose();
    _title.dispose();
    _body.dispose();
    for (final c in _items) {
      c.dispose();
    }
    for (final f in _itemFocus) {
      f.dispose();
    }
    super.dispose();
  }

  void _save() {
    n.title = _title.text;
    n.body = _body.text;
    for (var i = 0; i < _items.length && i < n.items.length; i++) {
      n.items[i].text = _items[i].text;
    }
    store.saveNote(n);
  }

  static final _rtlRe = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');
  bool get _rtl {
    final t = _body.text.trimLeft();
    final firstStrong = RegExp(r'[A-Za-z\u0600-\u06FF]').firstMatch(t);
    return firstStrong != null && _rtlRe.hasMatch(firstStrong.group(0)!);
  }

  bool _wasRtl = false;

  void _onBodyChanged(String _) {
    if (TextOps.continueList(_body, _lastBody)) {}
    _lastBody = _body.text;
    if (_wasRtl != _rtl) setState(() => _wasRtl = _rtl);
    _save();
  }

  /// Toggles the n-th "- [ ]" checkbox line from the preview.
  void _toggleCheckLine(int n) {
    final matches = RegExp(r'^(\s*[-*] \[)( |x|X)(\] )', multiLine: true).allMatches(_body.text).toList();
    if (n >= matches.length) return;
    final m = matches[n];
    final pos = m.start + m.group(1)!.length;
    final next = m.group(2) == ' ' ? 'x' : ' ';
    _body.text = _body.text.replaceRange(pos, pos + 1, next);
    _lastBody = _body.text;
    _save();
    setState(() {});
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
      if (n.type == NoteType.checklist) {
        if (isFinal && text.trim().isNotEmpty) {
          setState(() {
            n.items.add(ChecklistItem(text: text.trim()));
            _addItemController(text.trim());
          });
          _save();
        }
      } else {
        _body.text = '$_dictBase$sep$text';
        _body.selection = TextSelection.collapsed(offset: _body.text.length);
        _save();
      }
      if (isFinal) setState(() => _listening = false);
    });
    if (!ok && mounted) {
      toast(context, 'Speech recognition is not available on this device');
      return;
    }
    setState(() {
      _listening = true;
      _preview = false;
    });
  }

  Future<void> _addImage(bool camera) async {
    try {
      final p = await MediaService.pickImage(camera: camera);
      if (p == null) return;
      setState(() => n.images.add(p));
      _save();
    } catch (e) {
      if (mounted) toast(context, 'Could not add image: $e');
    }
  }

  Future<void> _setReminder() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: n.reminder ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (time == null) return;
    final when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (when.isBefore(DateTime.now())) {
      if (mounted) toast(context, 'Pick a time in the future');
      return;
    }
    n.reminder = when;
    _save();
    final ok = await ReminderService.schedule(n.id, n.title, n.locked ? 'Locked note' : n.plainText, when);
    if (mounted) {
      toast(context, ok ? 'Reminder set for ${dateTime(when)}' : 'Reminder saved (notifications unavailable)');
    }
    setState(() {});
  }

  Future<void> _toggleLock() async {
    if (store.settings.pin.isEmpty) {
      final pin = await askPin(context, title: 'Create a 4-digit PIN');
      if (pin == null || pin.length != 4) return;
      store.settings.pin = pin;
    }
    setState(() => n.locked = !n.locked);
    _save();
    if (mounted) toast(context, n.locked ? 'Note locked with your PIN' : 'Note unlocked');
  }

  void _labels() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Labels', style: Theme.of(ctx).textTheme.titleMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final l in store.labels)
                      FilterChip(
                        label: Text(l),
                        selected: n.labels.contains(l),
                        onSelected: (v) {
                          set(() => v ? n.labels.add(l) : n.labels.remove(l));
                          _save();
                          setState(() {});
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 18),
                      label: const Text('New label'),
                      onPressed: () async {
                        final l = await promptText(ctx, 'New label');
                        if (l == null || l.trim().isEmpty) return;
                        store.addLabel(l);
                        set(() => n.labels.add(l.trim()));
                        _save();
                        setState(() {});
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _colors() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < noteColors.length; i++)
                GestureDetector(
                  onTap: () {
                    setState(() => n.color = i);
                    _save();
                    Navigator.pop(ctx);
                  },
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: i == 0 ? Theme.of(ctx).colorScheme.surfaceContainerHighest : noteColor(ctx, i),
                    child: n.color == i
                        ? const Icon(Icons.check)
                        : (i == 0 ? const Icon(Icons.format_color_reset) : null),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String get _markdown => n.type == NoteType.checklist
      ? [if (n.body.isNotEmpty) n.body, ...n.items.map((i) => '- [${i.done ? 'x' : ' '}] ${i.text}')].join('\n')
      : n.body;

  void _export() {
    _save();
    final title = n.title.isEmpty ? 'Note' : n.title;
    showExportSheet(context, 'Share & export', [
      ExportOption(Icons.print, 'Print', () async => PdfService.printPdf(await PdfService.note(n), title)),
      ExportOption(
        Icons.picture_as_pdf,
        'Export as PDF',
        () async => PdfService.sharePdf(await PdfService.note(n), title),
      ),
      ExportOption(Icons.article, 'Export as Word (.doc)', () => ExportService.toWord(n.title, _markdown)),
      ExportOption(Icons.text_snippet, 'Export as text (.txt)', () => ExportService.toText(n.title, _markdown)),
      ExportOption(Icons.code, 'Export as Markdown (.md)', () => ExportService.toMarkdown(n.title, _markdown)),
      ExportOption(
        Icons.share,
        'Share as message',
        () => ExportService.shareText([if (n.title.isNotEmpty) n.title, n.plainText].join('\n\n'), subject: n.title),
      ),
    ]);
  }

  void _info() {
    final text = n.plainText;
    final words = countWords(text);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Note info'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Words: $words'),
            Text('Characters: ${text.length}'),
            Text('Characters (no spaces): ${text.replaceAll(RegExp(r'\s'), '').length}'),
            Text('Lines: ${text.isEmpty ? 0 : text.split('\n').length}'),
            Text('Reading time: ~${(words / 200).ceil()} min'),
            const Divider(),
            Text('Created: ${dateTime(n.created)}'),
            Text('Edited: ${dateTime(n.updated)}'),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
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
    if (mounted) toast(context, 'Replaced $count occurrence${count == 1 ? '' : 's'}');
  }

  void _convert() {
    setState(() {
      if (n.type == NoteType.text) {
        final lines = _body.text.split('\n').where((l) => l.trim().isNotEmpty);
        n.items = lines.map((l) {
          final m = RegExp(r'^\s*(- \[([ xX])\] |- |\* |\d+\. )?(.*)$').firstMatch(l)!;
          return ChecklistItem(text: m.group(3)!.trim(), done: (m.group(2) ?? ' ').toLowerCase() == 'x');
        }).toList();
        _body.text = '';
        _items.clear();
        _itemFocus.clear();
        for (final it in n.items) {
          _addItemController(it.text);
        }
        if (n.items.isEmpty) {
          n.items.add(ChecklistItem(text: ''));
          _addItemController('');
        }
        n.type = NoteType.checklist;
      } else {
        _save();
        final lines = n.items.where((i) => i.text.isNotEmpty).map((i) => '- [${i.done ? 'x' : ' '}] ${i.text}');
        _body.text = [if (_body.text.isNotEmpty) _body.text, ...lines].join('\n');
        n.items = [];
        _items.clear();
        _itemFocus.clear();
        n.type = NoteType.text;
      }
    });
    _save();
  }

  /// Stable re-order of checklist items (and their controllers).
  void _reorder(int Function(ChecklistItem a, ChecklistItem b) compare) {
    _save();
    setState(() {
      final pairs = List.generate(n.items.length, (i) => (n.items[i], _items[i], _itemFocus[i], i));
      pairs.sort((a, b) {
        final c = compare(a.$1, b.$1);
        return c != 0 ? c : a.$4 - b.$4;
      });
      n.items = pairs.map((p) => p.$1).toList();
      _items
        ..clear()
        ..addAll(pairs.map((p) => p.$2));
      _itemFocus
        ..clear()
        ..addAll(pairs.map((p) => p.$3));
    });
    _save();
  }

  Widget _checklist() {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (n.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: LinearProgressIndicator(
                    value: n.items.isEmpty ? 0 : n.doneCount / n.items.length,
                    borderRadius: BorderRadius.circular(6),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(width: 10),
                Text('${n.doneCount}/${n.items.length}', style: TextStyle(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: n.items.length,
          onReorderItem: (a, b) {
            setState(() {
              final it = n.items.removeAt(a);
              final c = _items.removeAt(a);
              final f = _itemFocus.removeAt(a);
              n.items.insert(b, it);
              _items.insert(b, c);
              _itemFocus.insert(b, f);
            });
            _save();
          },
          itemBuilder: (ctx, i) {
            final it = n.items[i];
            return Row(
              key: ObjectKey(it),
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator, size: 20)),
                ),
                Checkbox(
                  value: it.done,
                  onChanged: (v) {
                    setState(() => it.done = v ?? false);
                    if (n.checkedToBottom) {
                      _reorder((a, b) => (a.done ? 1 : 0) - (b.done ? 1 : 0));
                    } else {
                      _save();
                    }
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _items[i],
                    focusNode: _itemFocus[i],
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      filled: false,
                      hintText: 'List item',
                      isDense: true,
                    ),
                    style: TextStyle(
                      decoration: it.done ? TextDecoration.lineThrough : null,
                      color: it.done ? cs.onSurfaceVariant : null,
                    ),
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _save(),
                    onSubmitted: (_) {
                      setState(() {
                        n.items.insert(i + 1, ChecklistItem(text: ''));
                        _addItemController('', i + 1);
                      });
                      WidgetsBinding.instance.addPostFrameCallback((_) => _itemFocus[i + 1].requestFocus());
                    },
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () {
                    setState(() {
                      n.items.removeAt(i);
                      _items.removeAt(i).dispose();
                      _itemFocus.removeAt(i).dispose();
                    });
                    _save();
                  },
                ),
              ],
            );
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              setState(() {
                n.items.add(ChecklistItem(text: ''));
                _addItemController('');
              });
              WidgetsBinding.instance.addPostFrameCallback((_) => _itemFocus.last.requestFocus());
            },
            icon: const Icon(Icons.add),
            label: const Text('Add item'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = noteColor(context, n.color);
    final isText = n.type == NoteType.text;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _save(),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg ?? cs.surface,
          title: const SizedBox.shrink(),
          actions: [
            if (isText)
              IconButton(
                tooltip: _preview ? 'Edit' : 'Preview',
                icon: Icon(_preview ? Icons.edit : Icons.visibility_outlined),
                onPressed: () => setState(() => _preview = !_preview),
              ),
            IconButton(
              tooltip: 'Pin',
              icon: Icon(n.pinned ? Icons.push_pin : Icons.push_pin_outlined),
              onPressed: () {
                setState(() => n.pinned = !n.pinned);
                _save();
              },
            ),
            IconButton(
              tooltip: 'Favourite',
              icon: Icon(n.favorite ? Icons.star : Icons.star_border, color: n.favorite ? Colors.amber : null),
              onPressed: () {
                setState(() => n.favorite = !n.favorite);
                _save();
              },
            ),
            IconButton(tooltip: 'Share & export', icon: const Icon(Icons.ios_share), onPressed: _export),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'convert':
                    _convert();
                  case 'find':
                    _findReplace();
                  case 'info':
                    _info();
                  case 'versions':
                    _showVersions();
                  case 'lock':
                    _toggleLock();
                  case 'archive':
                    n.archived = !n.archived;
                    _save();
                    if (context.mounted) Navigator.pop(context);
                  case 'copy':
                    store.duplicateNote(n);
                    toast(context, 'Duplicated');
                  case 'uncheck':
                    setState(() {
                      for (final i in n.items) {
                        i.done = false;
                      }
                    });
                    _save();
                  case 'sortchecked':
                    _reorder((a, b) => (a.done ? 1 : 0) - (b.done ? 1 : 0));
                  case 'sortaz':
                    _reorder((a, b) => a.text.toLowerCase().compareTo(b.text.toLowerCase()));
                  case 'autobottom':
                    n.checkedToBottom = !n.checkedToBottom;
                    if (n.checkedToBottom) {
                      _reorder((a, b) => (a.done ? 1 : 0) - (b.done ? 1 : 0));
                    } else {
                      setState(() {});
                      _save();
                    }
                  case 'removechecked':
                    _save();
                    setState(() {
                      for (var i = n.items.length - 1; i >= 0; i--) {
                        if (n.items[i].done) {
                          n.items.removeAt(i);
                          _items.removeAt(i).dispose();
                          _itemFocus.removeAt(i).dispose();
                        }
                      }
                    });
                    _save();
                  case 'delete':
                    store.trashNote(n);
                    ReminderService.cancel(n.id);
                    if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'convert', child: Text(isText ? 'Convert to checklist' : 'Convert to text note')),
                if (isText) const PopupMenuItem(value: 'find', child: Text('Find & replace')),
                if (!isText) const PopupMenuItem(value: 'sortaz', child: Text('Sort A–Z')),
                if (!isText) const PopupMenuItem(value: 'sortchecked', child: Text('Move checked to bottom')),
                if (!isText)
                  CheckedPopupMenuItem(
                    value: 'autobottom',
                    checked: n.checkedToBottom,
                    child: const Text('Always keep checked at bottom'),
                  ),
                if (!isText) const PopupMenuItem(value: 'removechecked', child: Text('Delete checked items')),
                if (!isText) const PopupMenuItem(value: 'uncheck', child: Text('Uncheck all')),
                PopupMenuItem(value: 'lock', child: Text(n.locked ? 'Remove lock' : 'Lock note')),
                PopupMenuItem(value: 'archive', child: Text(n.archived ? 'Unarchive' : 'Archive')),
                const PopupMenuItem(value: 'copy', child: Text('Duplicate')),
                const PopupMenuItem(value: 'info', child: Text('Word count & info')),
                if (isText) const PopupMenuItem(value: 'versions', child: Text('Version history')),
                const PopupMenuItem(value: 'delete', child: Text('Move to trash')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: TextField(
                      controller: _title,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                      decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none, filled: false),
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => _save(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Text(relative(n.updated), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        if (n.locked) Icon(Icons.lock, size: 14, color: cs.onSurfaceVariant),
                        if (n.reminder != null)
                          InputChip(
                            avatar: const Icon(Icons.alarm, size: 16),
                            label: Text(dateTime(n.reminder!), style: const TextStyle(fontSize: 12)),
                            visualDensity: VisualDensity.compact,
                            onPressed: _setReminder,
                            onDeleted: () {
                              ReminderService.cancel(n.id);
                              setState(() => n.reminder = null);
                              _save();
                            },
                          ),
                        for (final l in n.labels)
                          Chip(
                            label: Text(l, style: const TextStyle(fontSize: 12)),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ),
                  if (n.images.isNotEmpty)
                    SizedBox(
                      height: 150,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(12),
                        children: [
                          for (final p in n.images)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => showDialog(
                                  context: context,
                                  builder: (ctx) => Dialog(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        InteractiveViewer(child: Image.file(File(p))),
                                        TextButton.icon(
                                          onPressed: () {
                                            setState(() => n.images.remove(p));
                                            _save();
                                            Navigator.pop(ctx);
                                          },
                                          icon: const Icon(Icons.delete_outline),
                                          label: const Text('Remove image'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(
                                    File(p),
                                    width: 140,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox(width: 140, child: Icon(Icons.broken_image)),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (isText)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _preview
                          ? GestureDetector(
                              onDoubleTap: () => setState(() => _preview = false),
                              child: _body.text.isEmpty
                                  ? Text(
                                      'Empty note — tap the pencil to write',
                                      style: TextStyle(color: cs.onSurfaceVariant),
                                    )
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        MarkdownView(
                                          _body.text,
                                          onToggleCheck: _toggleCheckLine,
                                          onLink: _openLink,
                                          collapsible: true,
                                        ),
                                        _backlinks(),
                                      ],
                                    ),
                            )
                          : TextField(
                              controller: _body,
                              textDirection: _rtl ? TextDirection.rtl : null,
                              maxLines: null,
                              minLines: 12,
                              autofocus: _body.text.isEmpty && n.title.isEmpty,
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
                              decoration: const InputDecoration(
                                hintText: 'Start writing…  Use the toolbar for headings, lists, tables and more.',
                                border: InputBorder.none,
                                filled: false,
                              ),
                              onChanged: _onBodyChanged,
                            ),
                    )
                  else
                    _checklist(),
                ],
              ),
            ),
            if (isText && !_preview)
              FormatToolbar(
                controller: _body,
                history: _history,
                extra: [
                  IconButton(
                    tooltip: 'Link to another note',
                    icon: const Icon(Icons.link_rounded),
                    onPressed: _insertLink,
                  ),
                ],
              ),
            Material(
              color: (bg ?? cs.surfaceContainerLow),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    IconButton(tooltip: 'Colour', icon: const Icon(Icons.palette_outlined), onPressed: _colors),
                    IconButton(tooltip: 'Labels', icon: const Icon(Icons.label_outline), onPressed: _labels),
                    IconButton(tooltip: 'Reminder', icon: const Icon(Icons.alarm_add), onPressed: _setReminder),
                    PopupMenuButton<bool>(
                      tooltip: 'Add image',
                      icon: const Icon(Icons.add_photo_alternate_outlined),
                      onSelected: _addImage,
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: true, child: Text('Take photo')),
                        PopupMenuItem(value: false, child: Text('Choose from gallery')),
                      ],
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilledButton.tonalIcon(
                        onPressed: _dictate,
                        icon: Icon(_listening ? Icons.stop_circle : Icons.mic),
                        label: Text(_listening ? 'Stop' : 'Dictate'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
