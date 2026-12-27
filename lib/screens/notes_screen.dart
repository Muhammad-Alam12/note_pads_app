import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/ad_service.dart';
import '../services/export_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/markdown_view.dart';
import 'dashboard_screen.dart' show noteTypeIcon;
import 'nav.dart';

enum NotesView { all, favorites, reminders, archive, trash, private }

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key, this.fixedType, this.initialView = NotesView.all});
  final NoteType? fixedType;
  final NotesView initialView;

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  String _search = '';
  String? _label;
  String? _folder;
  late NotesView _view = widget.initialView;
  bool _searching = false;
  final Set<String> _sel = {};
  bool get _selecting => _sel.isNotEmpty;

  void _toggle(Note n) => setState(() => _sel.contains(n.id) ? _sel.remove(n.id) : _sel.add(n.id));

  void _tap(BuildContext context, Note n) {
    if (_selecting) return _toggle(n);
    if (_view == NotesView.trash) {
      _actions(context, n);
    } else {
      openNote(context, n);
    }
  }

  List<Note> _selected(AppStore store) => store.notes.where((n) => _sel.contains(n.id)).toList();

  Future<void> _bulk(BuildContext context, String action, List<Note> all) async {
    final store = context.read<AppStore>();
    final list = _selected(store);
    switch (action) {
      case 'all':
        setState(() => _sel.addAll(all.map((n) => n.id)));
        return;
      case 'pin':
        final pin = !list.every((n) => n.pinned);
        for (final n in list) {
          n.pinned = pin;
        }
      case 'fav':
        final fav = !list.every((n) => n.favorite);
        for (final n in list) {
          n.favorite = fav;
        }
      case 'archive':
        for (final n in list) {
          n.archived = !n.archived;
        }
      case 'private':
        final hide = !list.every((n) => n.hidden);
        if (hide && store.settings.pin.isEmpty && context.mounted) {
          toast(context, 'Tip: set a PIN in Settings to protect Private notes');
        }
        for (final n in list) {
          n.hidden = hide;
          n.pinned = false;
        }
      case 'folder':
        final f = await pickFolder(context, allowManage: false, noneLabel: 'No folder');
        if (f == null) return;
        for (final n in list) {
          n.folder = f;
        }
        if (context.mounted) toast(context, f.isEmpty ? 'Removed from folder' : 'Moved to $f');
      case 'label':
        final l = await showModalBottomSheet<String>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final l in store.labels)
                  ListTile(
                    leading: const Icon(Icons.label_outline),
                    title: Text(l),
                    onTap: () => Navigator.pop(ctx, l),
                  ),
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('New label'),
                  onTap: () => Navigator.pop(ctx, '+'),
                ),
              ],
            ),
          ),
        );
        if (l == null || !context.mounted) return;
        final label = l == '+' ? await promptText(context, 'New label') : l;
        if (label == null || label.trim().isEmpty) return;
        store.addLabel(label);
        for (final n in list) {
          if (!n.labels.contains(label.trim())) n.labels.add(label.trim());
        }
      case 'share':
        final text = list
            .where((n) => !n.locked)
            .map((n) => [if (n.title.isNotEmpty) n.title, n.plainText].join('\n'))
            .join('\n\n———\n\n');
        await ExportService.shareText(text, subject: '${list.length} notes');
      case 'delete':
        if (_view == NotesView.trash) {
          if (!await confirm(context, 'Delete ${list.length} notes forever?', 'This cannot be undone.')) return;
          for (final n in list) {
            store.deleteNoteForever(n);
          }
        } else {
          for (final n in list) {
            store.trashNote(n);
          }
          if (context.mounted) toast(context, '${list.length} moved to trash');
        }
      case 'restore':
        for (final n in list) {
          store.restoreNote(n);
        }
    }
    store.changed();
    setState(_sel.clear);
  }

  PreferredSizeWidget _selectionBar(BuildContext context, List<Note> all) {
    final trash = _view == NotesView.trash;
    return AppBar(
      leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_sel.clear)),
      title: Text('${_sel.length} selected'),
      actions: [
        IconButton(
          tooltip: 'Select all',
          icon: const Icon(Icons.select_all),
          onPressed: () => _bulk(context, 'all', all),
        ),
        if (trash)
          IconButton(
            tooltip: 'Restore',
            icon: const Icon(Icons.restore),
            onPressed: () => _bulk(context, 'restore', all),
          )
        else ...[
          IconButton(
            tooltip: 'Pin',
            icon: const Icon(Icons.push_pin_outlined),
            onPressed: () => _bulk(context, 'pin', all),
          ),
          IconButton(
            tooltip: 'Label',
            icon: const Icon(Icons.label_outline),
            onPressed: () => _bulk(context, 'label', all),
          ),
        ],
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _bulk(context, 'delete', all),
        ),
        if (!trash)
          PopupMenuButton<String>(
            onSelected: (v) => _bulk(context, v, all),
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'folder', child: Text('Move to folder')),
              const PopupMenuItem(value: 'fav', child: Text('Favourite')),
              PopupMenuItem(value: 'archive', child: Text(_view == NotesView.archive ? 'Unarchive' : 'Archive')),
              PopupMenuItem(
                value: 'private',
                child: Text(_view == NotesView.private ? 'Remove from Private' : 'Move to Private'),
              ),
              const PopupMenuItem(value: 'share', child: Text('Share as text')),
            ],
          ),
      ],
    );
  }

  String get _title {
    if (widget.fixedType != null) {
      return switch (widget.fixedType!) {
        NoteType.checklist => 'Checklists',
        NoteType.voice => 'Voice notes',
        NoteType.sketch => 'Sketches',
        _ => 'Notes',
      };
    }
    return switch (_view) {
      NotesView.favorites => 'Favourites',
      NotesView.reminders => 'Reminders',
      NotesView.archive => 'Archive',
      NotesView.trash => 'Trash',
      NotesView.private => 'Private notes',
      _ => 'Notes',
    };
  }

  List<Note> _notes(AppStore store) {
    switch (_view) {
      case NotesView.archive:
        return store.archivedNotes..sort((a, b) => b.updated.compareTo(a.updated));
      case NotesView.trash:
        return store.trashedNotes..sort((a, b) => b.updated.compareTo(a.updated));
      case NotesView.private:
        return store.privateNotes;
      case NotesView.reminders:
        return store.activeNotes.where((n) => n.reminder != null).toList()
          ..sort((a, b) => a.reminder!.compareTo(b.reminder!));
      default:
        return store.queryNotes(
          search: _search,
          label: _label,
          folder: _folder,
          type: widget.fixedType,
          favoritesOnly: _view == NotesView.favorites,
        );
    }
  }

  void _create(BuildContext context) {
    if (widget.fixedType != null) {
      newNote(context, widget.fixedType!, label: _label);
      return;
    }
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in [
              (NoteType.text, 'Text note', 'Rich text with headings, lists and tables'),
              (NoteType.checklist, 'Checklist', 'To-dos and shopping lists'),
              (NoteType.voice, 'Voice note', 'Record audio or dictate to text'),
              (NoteType.sketch, 'Sketch', 'Draw or handwrite with your finger'),
            ])
              ListTile(
                leading: Icon(noteTypeIcon(t.$1)),
                title: Text(t.$2),
                subtitle: Text(t.$3),
                onTap: () {
                  Navigator.pop(ctx);
                  newNote(context, t.$1, label: _label, folder: _folder ?? '');
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _actions(BuildContext context, Note n) async {
    final store = context.read<AppStore>();
    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (n.deleted) ...[
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('Restore'),
                  onTap: () {
                    store.restoreNote(n);
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete_forever),
                  title: const Text('Delete forever'),
                  onTap: () {
                    store.deleteNoteForever(n);
                    Navigator.pop(ctx);
                  },
                ),
              ] else ...[
                ListTile(
                  leading: Icon(n.pinned ? Icons.push_pin : Icons.push_pin_outlined),
                  title: Text(n.pinned ? 'Unpin' : 'Pin to top'),
                  onTap: () {
                    n.pinned = !n.pinned;
                    store.changed();
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: Icon(n.favorite ? Icons.star : Icons.star_border),
                  title: Text(n.favorite ? 'Remove from favourites' : 'Add to favourites'),
                  onTap: () {
                    n.favorite = !n.favorite;
                    store.changed();
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: Icon(n.archived ? Icons.unarchive : Icons.archive_outlined),
                  title: Text(n.archived ? 'Unarchive' : 'Archive'),
                  onTap: () {
                    n.archived = !n.archived;
                    store.changed();
                    Navigator.pop(ctx);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.copy),
                  title: const Text('Duplicate'),
                  onTap: () {
                    store.duplicateNote(n);
                    Navigator.pop(ctx);
                  },
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < noteColors.length; i++)
                        GestureDetector(
                          onTap: () {
                            n.color = i;
                            store.changed();
                            Navigator.pop(ctx);
                          },
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: i == 0 ? Theme.of(ctx).colorScheme.surface : noteColor(ctx, i),
                            child: i == 0 ? const Icon(Icons.format_color_reset, size: 16) : null,
                          ),
                        ),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Move to trash'),
                  onTap: () {
                    store.trashNote(n);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final notes = _notes(store);
    final grid = store.settings.gridView;
    _sel.removeWhere((id) => !notes.any((n) => n.id == id));
    return PopScope(
      canPop: !_selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(_sel.clear);
      },
      child: Scaffold(
        appBar: _selecting
            ? _selectionBar(context, notes)
            : AppBar(
                title: _searching
                    ? TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Search notes',
                          border: InputBorder.none,
                          filled: false,
                        ),
                        onChanged: (v) => setState(() => _search = v),
                      )
                    : Text(_title),
                actions: [
                  IconButton(
                    icon: Icon(_searching ? Icons.close : Icons.search),
                    onPressed: () => setState(() {
                      _searching = !_searching;
                      _search = '';
                    }),
                  ),
                  if (widget.fixedType == null && _view == NotesView.all)
                    IconButton(
                      tooltip: 'Folders',
                      icon: Icon(_folder == null ? Icons.folder_outlined : Icons.folder_open_rounded),
                      onPressed: () async {
                        final f = await pickFolder(context, current: _folder);
                        if (f != null) setState(() => _folder = f.isEmpty ? null : f);
                      },
                    ),
                  IconButton(
                    icon: Icon(grid ? Icons.view_agenda_outlined : Icons.grid_view),
                    tooltip: grid ? 'List view' : 'Grid view',
                    onPressed: () {
                      store.settings.gridView = !grid;
                      store.changed();
                    },
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v.startsWith('sort:')) {
                        store.settings.sort = v.substring(5);
                        store.changed();
                      } else if (v == 'empty') {
                        confirm(context, 'Empty trash?', 'All notes in the trash will be deleted forever.').then((ok) {
                          if (ok) store.emptyTrash();
                        });
                      } else if (v == 'private') {
                        openPrivateNotes(context);
                      } else if (v == 'select') {
                        if (notes.isNotEmpty) setState(() => _sel.add(notes.first.id));
                      } else {
                        setState(() => _view = NotesView.values.byName(v));
                      }
                    },
                    itemBuilder: (_) => [
                      if (widget.fixedType == null) ...[
                        const PopupMenuItem(value: 'all', child: Text('All notes')),
                        const PopupMenuItem(value: 'favorites', child: Text('Favourites')),
                        const PopupMenuItem(value: 'reminders', child: Text('Reminders')),
                        const PopupMenuItem(value: 'archive', child: Text('Archive')),
                        const PopupMenuItem(value: 'trash', child: Text('Trash')),
                        const PopupMenuItem(value: 'private', child: Text('Private notes 🔒')),
                        const PopupMenuItem(value: 'select', child: Text('Select notes')),
                        const PopupMenuDivider(),
                      ],
                      CheckedPopupMenuItem(
                        value: 'sort:updated',
                        checked: store.settings.sort == 'updated',
                        child: const Text('Sort: last edited'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'sort:created',
                        checked: store.settings.sort == 'created',
                        child: const Text('Sort: date created'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'sort:title',
                        checked: store.settings.sort == 'title',
                        child: const Text('Sort: title A–Z'),
                      ),
                      CheckedPopupMenuItem(
                        value: 'sort:color',
                        checked: store.settings.sort == 'color',
                        child: const Text('Sort: colour'),
                      ),
                      if (_view == NotesView.trash) const PopupMenuItem(value: 'empty', child: Text('Empty trash')),
                    ],
                  ),
                ],
              ),
        body: Column(
          children: [
            if (!_selecting) const AdBanner(AdSlot.bannerNotes),
            if (_view == NotesView.all && widget.fixedType == null)
              SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _label == null,
                        onSelected: (_) => setState(() => _label = null),
                      ),
                    ),
                    for (final l in store.labels)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: GestureDetector(
                          onLongPress: () async {
                            if (await confirm(context, 'Delete label "$l"?', 'Notes keep their content.')) {
                              store.deleteLabel(l);
                              if (_label == l) setState(() => _label = null);
                            }
                          },
                          child: ChoiceChip(
                            label: Text(l),
                            selected: _label == l,
                            onSelected: (_) => setState(() => _label = l),
                          ),
                        ),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 18),
                      label: const Text('Label'),
                      onPressed: () async {
                        final l = await promptText(context, 'New label', hint: 'e.g. Work, Study, Ideas');
                        if (l != null) store.addLabel(l);
                      },
                    ),
                  ],
                ),
              ),
            if (_folder != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: InputChip(
                    avatar: const Icon(Icons.folder_open_rounded, size: 18, color: Qalam.saffron),
                    label: Text(_folder!),
                    onDeleted: () => setState(() => _folder = null),
                  ),
                ),
              ),
            if (_view == NotesView.trash && notes.isNotEmpty)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Long-press a note to restore or delete it forever.'),
              ),
            Expanded(
              child: notes.isEmpty
                  ? EmptyState(
                      icon: _view == NotesView.trash ? Icons.delete_outline : Icons.note_alt_outlined,
                      title: _search.isNotEmpty ? 'No matches' : 'Nothing here yet',
                      subtitle: _view == NotesView.all ? 'Tap + to create a note.' : '',
                    )
                  : grid
                  ? _MasonryGrid(notes: notes, selected: _sel, onTap: (n) => _tap(context, n), onLong: _toggle)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                      itemCount: notes.length,
                      itemBuilder: (_, i) => NoteCard(
                        note: notes[i],
                        selected: _sel.contains(notes[i].id),
                        onTap: () => _tap(context, notes[i]),
                        onLongPress: () => _toggle(notes[i]),
                      ),
                    ),
            ),
          ],
        ),
        floatingActionButton:
            _selecting || _view == NotesView.trash || _view == NotesView.archive || _view == NotesView.private
            ? null
            : FloatingActionButton.extended(
                heroTag: null,
                onPressed: () => _create(context),
                icon: const Icon(Icons.add),
                label: const Text('New'),
              ),
      ),
    );
  }
}

/// Bottom sheet listing folders as a tree. Returns the chosen path,
/// '' for "no folder", or null when dismissed.
Future<String?> pickFolder(
  BuildContext context, {
  String? current,
  bool allowManage = true,
  String noneLabel = 'All notes',
}) {
  final store = context.read<AppStore>();
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final folders = store.allFolders;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text('Folders', style: TextStyle(fontFamily: Qalam.serif, fontSize: 22)),
                ),
                ListTile(
                  leading: const Icon(Icons.all_inbox_rounded),
                  title: Text(noneLabel),
                  selected: current == null || current.isEmpty,
                  onTap: () => Navigator.pop(ctx, ''),
                ),
                for (final f in folders)
                  ListTile(
                    contentPadding: EdgeInsets.only(left: 16.0 + 20 * (f.split('/').length - 1), right: 4),
                    leading: Icon(
                      current == f ? Icons.folder_open_rounded : Icons.folder_rounded,
                      color: Qalam.saffron,
                    ),
                    title: Text(f.split('/').last),
                    subtitle: f.contains('/') ? Text(f, style: const TextStyle(fontSize: 11)) : null,
                    selected: current == f,
                    trailing: allowManage
                        ? PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'sub') {
                                final name = await promptText(ctx, 'New folder inside ${f.split('/').last}');
                                if (name != null && name.trim().isNotEmpty) {
                                  store.addFolder('$f/${name.trim()}');
                                  set(() {});
                                }
                              } else if (v == 'delete') {
                                if (await confirm(
                                  ctx,
                                  'Delete folder "${f.split('/').last}"?',
                                  'Notes inside are kept and moved out of the folder.',
                                )) {
                                  store.deleteFolder(f);
                                  set(() {});
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'sub', child: Text('New sub-folder')),
                              PopupMenuItem(value: 'delete', child: Text('Delete folder')),
                            ],
                          )
                        : Text('${store.folderCount(f)}'),
                    onTap: () => Navigator.pop(ctx, f),
                  ),
                ListTile(
                  leading: const Icon(Icons.create_new_folder_outlined),
                  title: const Text('New folder'),
                  onTap: () async {
                    final name = await promptText(ctx, 'New folder', hint: 'e.g. Work, Study/Semester 2');
                    if (name != null && name.trim().isNotEmpty) {
                      store.addFolder(name.trim());
                      set(() {});
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Two-column staggered layout without extra packages.
class _MasonryGrid extends StatelessWidget {
  const _MasonryGrid({required this.notes, required this.onTap, required this.onLong, this.selected = const {}});
  final List<Note> notes;
  final Set<String> selected;
  final void Function(Note) onTap;
  final void Function(Note) onLong;

  @override
  Widget build(BuildContext context) {
    final left = <Note>[], right = <Note>[];
    for (var i = 0; i < notes.length; i++) {
      (i.isEven ? left : right).add(notes[i]);
    }
    Widget col(List<Note> list) => Expanded(
      child: Column(
        children: [
          for (final n in list)
            NoteCard(
              note: n,
              compact: true,
              selected: selected.contains(n.id),
              onTap: () => onTap(n),
              onLongPress: () => onLong(n),
            ),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 96),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [col(left), col(right)]),
    );
  }
}

class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    this.onLongPress,
    this.compact = false,
    this.selected = false,
  });
  final bool selected;
  final Note note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = noteColor(context, note.color);
    final n = note;
    Widget preview;
    if (n.locked) {
      preview = Row(
        children: [
          Icon(Icons.lock, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          const Text('Locked note'),
        ],
      );
    } else {
      switch (n.type) {
        case NoteType.checklist:
          preview = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final it in n.items.where((i) => i.text.isNotEmpty).take(compact ? 5 : 3))
                Row(
                  children: [
                    Icon(
                      it.done ? Icons.check_box : Icons.check_box_outline_blank,
                      size: 16,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        it.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(decoration: it.done ? TextDecoration.lineThrough : null),
                      ),
                    ),
                  ],
                ),
              if (n.items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: LinearProgressIndicator(
                    value: n.doneCount / n.items.length,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          );
        case NoteType.voice:
          preview = Row(
            children: [
              Icon(Icons.graphic_eq, color: cs.primary),
              const SizedBox(width: 6),
              Text(n.audioPath == null ? 'No recording' : duration(n.audioSeconds)),
              if (n.body.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(child: Text(n.body, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
            ],
          );
        case NoteType.sketch:
          preview = SizedBox(
            height: 90,
            child: CustomPaint(painter: SketchPreviewPainter(n.strokes), size: Size.infinite),
          );
        default:
          preview = ClipRect(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: compact ? 160 : 70),
              child: IgnorePointer(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: MarkdownView(n.body, maxBlocks: compact ? 8 : 3),
                ),
              ),
            ),
          );
      }
    }
    final card = PaperCard(
      tint: bg,
      spine: noteSpines[n.color.clamp(0, noteSpines.length - 1)],
      ruled: n.type == NoteType.text && !n.locked,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!n.locked && n.images.isNotEmpty && File(n.images.first).existsSync())
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(n.images.first),
                  height: compact ? 110 : 80,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          Row(
            children: [
              if (n.pinned)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.push_pin, size: 14, color: cs.primary),
                ),
              if (n.favorite)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.star, size: 14, color: Colors.amber),
                ),
              Expanded(
                child: Text(
                  n.title.isEmpty ? 'Untitled' : n.title,
                  style: const TextStyle(fontFamily: Qalam.serif, fontSize: 19, height: 1.15),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          preview,
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(relative(n.updated), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
              if (n.reminder != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.alarm, size: 12, color: cs.onSurfaceVariant),
                    Text(' ${relative(n.reminder!)}', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  ],
                ),
              for (final l in n.labels.take(2))
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(l, style: const TextStyle(fontSize: 11)),
                ),
            ],
          ),
        ],
      ),
    );
    if (!selected) return card;
    return Stack(
      children: [
        card,
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              margin: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Qalam.saffron, width: 3),
                color: Qalam.saffron.withValues(alpha: 0.08),
              ),
            ),
          ),
        ),
        const Positioned(
          top: 12,
          right: 12,
          child: CircleAvatar(
            radius: 12,
            backgroundColor: Qalam.saffron,
            child: Icon(Icons.check, size: 16, color: Qalam.ink),
          ),
        ),
      ],
    );
  }
}

class SketchPreviewPainter extends CustomPainter {
  SketchPreviewPainter(this.strokes);
  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    if (strokes.isEmpty) return;
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final s in strokes) {
      for (var i = 0; i + 1 < s.points.length; i += 2) {
        minX = minX < s.points[i] ? minX : s.points[i];
        maxX = maxX > s.points[i] ? maxX : s.points[i];
        minY = minY < s.points[i + 1] ? minY : s.points[i + 1];
        maxY = maxY > s.points[i + 1] ? maxY : s.points[i + 1];
      }
    }
    final w = (maxX - minX).clamp(1, double.infinity), h = (maxY - minY).clamp(1, double.infinity);
    final scale = [size.width / w, size.height / h, 1.0].reduce((a, b) => a < b ? a : b);
    canvas.save();
    canvas.translate(-minX * scale, -minY * scale);
    for (final s in strokes) {
      final p = Paint()
        ..color = Color(s.color)
        ..strokeWidth = (s.width * scale).clamp(1, 10).toDouble()
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      for (var i = 0; i + 1 < s.points.length; i += 2) {
        final x = s.points[i] * scale, y = s.points[i + 1] * scale;
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SketchPreviewPainter old) => true;
}
