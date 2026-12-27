import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';

/// Where the app state is persisted. Swapped for [MemoryStorage] in tests.
abstract class Storage {
  Future<Map<String, dynamic>?> load();
  Future<void> save(Map<String, dynamic> data);
}

class MemoryStorage implements Storage {
  MemoryStorage([this.data]);
  Map<String, dynamic>? data;
  @override
  Future<Map<String, dynamic>?> load() async => data;
  @override
  Future<void> save(Map<String, dynamic> d) async => data = d;
}

class FileStorage implements Storage {
  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/notepads_data.json');
  }

  @override
  Future<Map<String, dynamic>?> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      return Map<String, dynamic>.from(jsonDecode(await f.readAsString()));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    final f = await _file();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(f.path);
  }
}

const _uuid = Uuid();
String newId() => _uuid.v4();

/// Single source of truth for the app.
class AppStore extends ChangeNotifier {
  AppStore(this._storage);
  final Storage _storage;
  Timer? _saveTimer;
  bool loaded = false;

  List<Note> notes = [];
  List<Doc> docs = [];
  List<SheetDoc> sheets = [];
  List<Expense> expenses = [];
  List<KhataParty> parties = [];
  List<KhataEntry> khata = [];
  List<Habit> habits = [];
  List<String> labels = [];

  /// Folder paths ("Work", "Work/Projects"); kept so empty folders persist.
  List<String> folders = [];
  AppSettings settings = AppSettings();

  /// Session unlock flag for the app PIN and locked notes.
  bool unlocked = false;

  Future<void> load() async {
    final data = await _storage.load();
    if (data != null) importJson(data, notify: false);
    loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'notes': notes.map((e) => e.toJson()).toList(),
    'docs': docs.map((e) => e.toJson()).toList(),
    'sheets': sheets.map((e) => e.toJson()).toList(),
    'expenses': expenses.map((e) => e.toJson()).toList(),
    'parties': parties.map((e) => e.toJson()).toList(),
    'khata': khata.map((e) => e.toJson()).toList(),
    'habits': habits.map((e) => e.toJson()).toList(),
    'labels': labels,
    'folders': folders,
    'settings': settings.toJson(),
  };

  List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) =>
      ((v as List?) ?? []).map((e) => f(Map<String, dynamic>.from(e))).toList();

  void importJson(Map<String, dynamic> d, {bool notify = true}) {
    notes = _list(d['notes'], Note.fromJson);
    docs = _list(d['docs'], Doc.fromJson);
    sheets = _list(d['sheets'], SheetDoc.fromJson);
    expenses = _list(d['expenses'], Expense.fromJson);
    parties = _list(d['parties'], KhataParty.fromJson);
    khata = _list(d['khata'], KhataEntry.fromJson);
    habits = _list(d['habits'], Habit.fromJson);
    labels = List<String>.from(d['labels'] ?? const []);
    folders = List<String>.from(d['folders'] ?? const []);
    if (d['settings'] != null) {
      settings = AppSettings.fromJson(Map<String, dynamic>.from(d['settings']));
    }
    if (notify) changed();
  }

  /// Call after any mutation: notifies listeners and saves (debounced).
  void changed() {
    notifyListeners();
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), flush);
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    await _storage.save(toJson());
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }

  // ---------------- Notes ----------------
  List<Note> get activeNotes => notes.where((n) => !n.deleted && !n.archived && !n.hidden).toList();
  List<Note> get archivedNotes => notes.where((n) => n.archived && !n.deleted && !n.hidden).toList();
  List<Note> get privateNotes =>
      notes.where((n) => n.hidden && !n.deleted).toList()..sort((a, b) => b.updated.compareTo(a.updated));
  List<Note> get trashedNotes => notes.where((n) => n.deleted).toList();

  Note? noteById(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Note createNote({NoteType type = NoteType.text, String title = '', String body = ''}) {
    final n = Note(id: newId(), type: type, title: title, body: body);
    notes.insert(0, n);
    changed();
    return n;
  }

  void saveNote(Note n) {
    n.updated = DateTime.now();
    if (!notes.contains(n)) notes.insert(0, n);
    changed();
  }

  /// Removes a note that was never filled in.
  void discardIfEmpty(Note n) {
    final empty =
        n.title.trim().isEmpty &&
        n.body.trim().isEmpty &&
        n.items.every((i) => i.text.trim().isEmpty) &&
        n.images.isEmpty &&
        n.audioPath == null &&
        n.strokes.isEmpty;
    if (empty) {
      notes.remove(n);
      changed();
    }
  }

  void trashNote(Note n) {
    n.deleted = true;
    n.pinned = false;
    changed();
  }

  void restoreNote(Note n) {
    n.deleted = false;
    changed();
  }

  void deleteNoteForever(Note n) {
    notes.remove(n);
    for (final p in n.images) {
      _tryDelete(p);
    }
    if (n.audioPath != null) _tryDelete(n.audioPath!);
    changed();
  }

  void emptyTrash() {
    for (final n in trashedNotes) {
      deleteNoteForever(n);
    }
  }

  void _tryDelete(String path) {
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  Note duplicateNote(Note n) {
    final copy = Note.fromJson(n.toJson()..['id'] = newId());
    copy.title = n.title.isEmpty ? '' : '${n.title} (copy)';
    copy.created = DateTime.now();
    copy.updated = DateTime.now();
    copy.reminder = null;
    notes.insert(0, copy);
    changed();
    return copy;
  }

  void addLabel(String l) {
    final t = l.trim();
    if (t.isEmpty || labels.contains(t)) return;
    labels.add(t);
    changed();
  }

  void deleteLabel(String l) {
    labels.remove(l);
    for (final n in notes) {
      n.labels.remove(l);
    }
    changed();
  }

  /// Every folder path in use, sorted, including parents of nested ones.
  List<String> get allFolders {
    final set = <String>{};
    for (final f in [...folders, ...notes.where((n) => !n.deleted).map((n) => n.folder)]) {
      if (f.isEmpty) continue;
      final parts = f.split('/');
      for (var i = 1; i <= parts.length; i++) {
        set.add(parts.take(i).join('/'));
      }
    }
    return set.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  void addFolder(String path) {
    final p = path.split('/').map((s) => s.trim()).where((s) => s.isNotEmpty).join('/');
    if (p.isEmpty || folders.contains(p)) return;
    folders.add(p);
    changed();
  }

  /// Deletes a folder (and sub-folders); its notes move to "no folder".
  void deleteFolder(String path) {
    folders.removeWhere((f) => f == path || f.startsWith('$path/'));
    for (final n in notes) {
      if (n.folder == path || n.folder.startsWith('$path/')) n.folder = '';
    }
    changed();
  }

  int folderCount(String path) => activeNotes.where((n) => n.folder == path || n.folder.startsWith('$path/')).length;

  /// Notes filtered, searched and sorted, pinned first.
  List<Note> queryNotes({
    String search = '',
    String? label,
    String? folder,
    NoteType? type,
    bool favoritesOnly = false,
    String? sort,
  }) {
    final q = search.trim().toLowerCase();
    var list = activeNotes.where((n) {
      if (folder != null && n.folder != folder && !n.folder.startsWith('$folder/')) return false;
      if (label != null && !n.labels.contains(label)) return false;
      if (type != null && n.type != type) return false;
      if (favoritesOnly && !n.favorite) return false;
      if (q.isEmpty) return true;
      if (n.locked && !unlocked) return n.title.toLowerCase().contains(q);
      return n.title.toLowerCase().contains(q) ||
          n.plainText.toLowerCase().contains(q) ||
          n.labels.any((l) => l.toLowerCase().contains(q));
    }).toList();
    final s = sort ?? settings.sort;
    int cmp(Note a, Note b) {
      switch (s) {
        case 'created':
          return b.created.compareTo(a.created);
        case 'title':
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case 'color':
          return a.color.compareTo(b.color);
        default:
          return b.updated.compareTo(a.updated);
      }
    }

    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return cmp(a, b);
    });
    return list;
  }

  // ---------------- Docs ----------------
  Doc createDoc({String title = '', String content = ''}) {
    final d = Doc(id: newId(), title: title, content: content);
    docs.insert(0, d);
    changed();
    return d;
  }

  void saveDoc(Doc d) {
    d.updated = DateTime.now();
    changed();
  }

  void deleteDoc(Doc d) {
    docs.remove(d);
    changed();
  }

  // ---------------- Sheets ----------------
  SheetDoc createSheet({String title = ''}) {
    final s = SheetDoc(id: newId(), title: title);
    sheets.insert(0, s);
    changed();
    return s;
  }

  void saveSheet(SheetDoc s) {
    s.updated = DateTime.now();
    changed();
  }

  void deleteSheet(SheetDoc s) {
    sheets.remove(s);
    changed();
  }

  // ---------------- Expenses ----------------
  void addExpense(Expense e) {
    expenses.add(e);
    expenses.sort((a, b) => b.date.compareTo(a.date));
    changed();
  }

  void updateExpense() {
    expenses.sort((a, b) => b.date.compareTo(a.date));
    changed();
  }

  /// Posts copies of repeating expenses / income that have come due.
  /// Returns how many were added.
  int postRecurring([DateTime? now]) {
    final today = now ?? DateTime.now();
    var added = 0;
    for (final t in List.of(expenses.where((e) => e.repeats))) {
      var due = t.nextDue ?? t.advance(t.date);
      var guard = 0;
      while (!due.isAfter(today) && guard++ < 400) {
        expenses.add(
          Expense(
            id: newId(),
            amount: t.amount,
            isIncome: t.isIncome,
            category: t.category,
            note: t.note,
            method: t.method,
            date: due,
          ),
        );
        added++;
        due = t.advance(due);
      }
      t.nextDue = due;
    }
    if (added > 0) {
      expenses.sort((a, b) => b.date.compareTo(a.date));
      changed();
    }
    return added;
  }

  /// All-time balance per payment method / wallet (Cash, Bank, JazzCash…).
  Map<String, double> balanceByMethod() {
    final m = <String, double>{};
    for (final e in expenses) {
      m[e.method] = (m[e.method] ?? 0) + e.signed;
    }
    return m;
  }

  void deleteExpense(Expense e) {
    expenses.remove(e);
    changed();
  }

  List<Expense> expensesInMonth(DateTime month) =>
      expenses.where((e) => e.date.year == month.year && e.date.month == month.month).toList();

  double totalIncome(List<Expense> list) => list.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);
  double totalSpent(List<Expense> list) => list.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);

  Map<String, double> spendByCategory(List<Expense> list) {
    final m = <String, double>{};
    for (final e in list.where((e) => !e.isIncome)) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    final sorted = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  // ---------------- Khata ----------------
  KhataParty addParty(String name, {String phone = '', bool supplier = false}) {
    final p = KhataParty(id: newId(), name: name.trim(), phone: phone.trim(), isSupplier: supplier);
    parties.add(p);
    changed();
    return p;
  }

  void deleteParty(KhataParty p) {
    parties.remove(p);
    khata.removeWhere((e) => e.partyId == p.id);
    changed();
  }

  void addKhataEntry(KhataEntry e) {
    khata.add(e);
    changed();
  }

  void deleteKhataEntry(KhataEntry e) {
    khata.remove(e);
    changed();
  }

  List<KhataEntry> entriesFor(String partyId) =>
      khata.where((e) => e.partyId == partyId).toList()..sort((a, b) => b.date.compareTo(a.date));

  /// Positive = they owe you ("You will get"); negative = you owe them.
  double balanceFor(String partyId) => khata.where((e) => e.partyId == partyId).fold(0.0, (s, e) => s + e.signed);

  double get totalToReceive => parties.map((p) => balanceFor(p.id)).where((b) => b > 0).fold(0.0, (s, b) => s + b);

  double get totalToPay => parties.map((p) => balanceFor(p.id)).where((b) => b < 0).fold(0.0, (s, b) => s - b);

  // ---------------- Habits ----------------
  Habit addHabit(String name, int color) {
    final h = Habit(id: newId(), name: name.trim(), color: color);
    habits.add(h);
    changed();
    return h;
  }

  void toggleHabit(Habit h, DateTime day) {
    final k = Habit.key(day);
    if (!h.done.remove(k)) h.done.add(k);
    changed();
  }

  void deleteHabit(Habit h) {
    habits.remove(h);
    changed();
  }

  // ---------------- Global search ----------------
  List<SearchHit> searchAll(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final hits = <SearchHit>[];
    for (final n in queryNotes(search: q)) {
      hits.add(SearchHit('Note', n.title.isEmpty ? 'Untitled note' : n.title, n));
    }
    for (final d in docs) {
      if (d.title.toLowerCase().contains(q) || d.content.toLowerCase().contains(q)) {
        hits.add(SearchHit('Document', d.title.isEmpty ? 'Untitled document' : d.title, d));
      }
    }
    for (final s in sheets) {
      if (s.title.toLowerCase().contains(q) || s.cells.values.any((v) => v.toLowerCase().contains(q))) {
        hits.add(SearchHit('Sheet', s.title.isEmpty ? 'Untitled sheet' : s.title, s));
      }
    }
    for (final p in parties) {
      if (p.name.toLowerCase().contains(q) || p.phone.contains(q)) {
        hits.add(SearchHit('Khata', p.name, p));
      }
    }
    for (final e in expenses) {
      if (e.note.toLowerCase().contains(q) || e.category.toLowerCase().contains(q)) {
        hits.add(
          SearchHit(e.isIncome ? 'Income' : 'Expense', '${e.category}${e.note.isEmpty ? '' : ' · ${e.note}'}', e),
        );
      }
    }
    return hits;
  }
}

class SearchHit {
  SearchHit(this.kind, this.title, this.item);
  final String kind;
  final String title;
  final Object item;
}
