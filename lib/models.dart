// Data models for NotePads Pro. Everything is plain Dart with JSON
// (de)serialisation so the whole app state can be saved as one file and
// exported / restored as a backup.

enum NoteType { text, checklist, voice, sketch }

DateTime _date(dynamic v) => v is String ? (DateTime.tryParse(v) ?? DateTime.now()) : DateTime.now();

double _num(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class ChecklistItem {
  ChecklistItem({required this.text, this.done = false});
  String text;
  bool done;

  Map<String, dynamic> toJson() => {'t': text, 'd': done};
  factory ChecklistItem.fromJson(Map<String, dynamic> j) =>
      ChecklistItem(text: j['t'] as String? ?? '', done: j['d'] == true);
}

/// One stroke of a sketch: colour, width and points (x,y pairs).
class Stroke {
  Stroke({required this.color, required this.width, List<double>? points}) : points = points ?? [];
  int color;
  double width;
  final List<double> points;

  Map<String, dynamic> toJson() => {'c': color, 'w': width, 'p': points};
  factory Stroke.fromJson(Map<String, dynamic> j) => Stroke(
    color: j['c'] as int? ?? 0xFF000000,
    width: _num(j['w']),
    points: ((j['p'] as List?) ?? []).map(_num).toList(),
  );
}

class Note {
  Note({
    required this.id,
    this.type = NoteType.text,
    this.title = '',
    this.body = '',
    List<ChecklistItem>? items,
    this.color = 0,
    this.pinned = false,
    this.archived = false,
    this.deleted = false,
    this.locked = false,
    this.favorite = false,
    this.hidden = false,
    this.checkedToBottom = false,
    List<String>? labels,
    List<String>? images,
    this.audioPath,
    this.audioSeconds = 0,
    List<Stroke>? strokes,
    this.reminder,
    DateTime? created,
    DateTime? updated,
  }) : items = items ?? [],
       labels = labels ?? [],
       images = images ?? [],
       strokes = strokes ?? [],
       created = created ?? DateTime.now(),
       updated = updated ?? DateTime.now();

  final String id;
  NoteType type;
  String title;
  String body;
  List<ChecklistItem> items;

  /// Index into [noteColors]; 0 = default.
  int color;
  bool pinned;
  bool archived;
  bool deleted;
  bool locked;
  bool favorite;

  /// Lives in the Private folder (needs PIN / fingerprint to view).
  bool hidden;

  /// Checklist: move ticked items to the bottom automatically.
  bool checkedToBottom;
  List<String> labels;
  List<String> images;
  String? audioPath;
  int audioSeconds;
  List<Stroke> strokes;
  DateTime? reminder;
  DateTime created;
  DateTime updated;

  int get doneCount => items.where((i) => i.done).length;

  /// Plain text used for search, previews and exports.
  String get plainText {
    switch (type) {
      case NoteType.checklist:
        final list = items.map((i) => '${i.done ? '[x]' : '[ ]'} ${i.text}');
        return [if (body.isNotEmpty) body, ...list].join('\n');
      default:
        return body;
    }
  }

  int get wordCount => countWords(plainText);

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'title': title,
    'body': body,
    'items': items.map((e) => e.toJson()).toList(),
    'color': color,
    'pinned': pinned,
    'archived': archived,
    'deleted': deleted,
    'locked': locked,
    'favorite': favorite,
    'hidden': hidden,
    'checkedToBottom': checkedToBottom,
    'labels': labels,
    'images': images,
    'audioPath': audioPath,
    'audioSeconds': audioSeconds,
    'strokes': strokes.map((e) => e.toJson()).toList(),
    'reminder': reminder?.toIso8601String(),
    'created': created.toIso8601String(),
    'updated': updated.toIso8601String(),
  };

  factory Note.fromJson(Map<String, dynamic> j) => Note(
    id: j['id'] as String,
    type: NoteType.values.firstWhere((t) => t.name == j['type'], orElse: () => NoteType.text),
    title: j['title'] as String? ?? '',
    body: j['body'] as String? ?? '',
    items: ((j['items'] as List?) ?? []).map((e) => ChecklistItem.fromJson(Map<String, dynamic>.from(e))).toList(),
    color: j['color'] as int? ?? 0,
    pinned: j['pinned'] == true,
    archived: j['archived'] == true,
    deleted: j['deleted'] == true,
    locked: j['locked'] == true,
    favorite: j['favorite'] == true,
    hidden: j['hidden'] == true,
    checkedToBottom: j['checkedToBottom'] == true,
    labels: List<String>.from(j['labels'] ?? const []),
    images: List<String>.from(j['images'] ?? const []),
    audioPath: j['audioPath'] as String?,
    audioSeconds: j['audioSeconds'] as int? ?? 0,
    strokes: ((j['strokes'] as List?) ?? []).map((e) => Stroke.fromJson(Map<String, dynamic>.from(e))).toList(),
    reminder: j['reminder'] == null ? null : _date(j['reminder']),
    created: _date(j['created']),
    updated: _date(j['updated']),
  );
}

/// A long-form "Word" style document written in light markdown.
class Doc {
  Doc({required this.id, this.title = '', this.content = '', this.folder = '', DateTime? created, DateTime? updated})
    : created = created ?? DateTime.now(),
      updated = updated ?? DateTime.now();
  final String id;
  String title;
  String content;
  String folder;
  DateTime created;
  DateTime updated;

  int get wordCount => countWords(content);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'content': content,
    'folder': folder,
    'created': created.toIso8601String(),
    'updated': updated.toIso8601String(),
  };
  factory Doc.fromJson(Map<String, dynamic> j) => Doc(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    content: j['content'] as String? ?? '',
    folder: j['folder'] as String? ?? '',
    created: _date(j['created']),
    updated: _date(j['updated']),
  );
}

/// An "Excel" style spreadsheet. Cells are keyed like "A1".
class SheetDoc {
  SheetDoc({
    required this.id,
    this.title = '',
    this.rows = 30,
    this.cols = 8,
    Map<String, String>? cells,
    Map<int, double>? colWidths,
    DateTime? updated,
  }) : cells = cells ?? {},
       colWidths = colWidths ?? {},
       updated = updated ?? DateTime.now();
  final String id;
  String title;
  int rows;
  int cols;
  Map<String, String> cells;
  Map<int, double> colWidths;
  DateTime updated;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'rows': rows,
    'cols': cols,
    'cells': cells,
    'colWidths': colWidths.map((k, v) => MapEntry('$k', v)),
    'updated': updated.toIso8601String(),
  };
  factory SheetDoc.fromJson(Map<String, dynamic> j) => SheetDoc(
    id: j['id'] as String,
    title: j['title'] as String? ?? '',
    rows: j['rows'] as int? ?? 30,
    cols: j['cols'] as int? ?? 8,
    cells: Map<String, String>.from(j['cells'] ?? const {}),
    colWidths: ((j['colWidths'] as Map?) ?? {}).map((k, v) => MapEntry(int.parse('$k'), _num(v))),
    updated: _date(j['updated']),
  );
}

class Expense {
  Expense({
    required this.id,
    required this.amount,
    this.isIncome = false,
    this.category = 'Other',
    this.note = '',
    this.method = 'Cash',
    DateTime? date,
  }) : date = date ?? DateTime.now();
  final String id;
  double amount;
  bool isIncome;
  String category;
  String note;
  String method;
  DateTime date;

  double get signed => isIncome ? amount : -amount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'isIncome': isIncome,
    'category': category,
    'note': note,
    'method': method,
    'date': date.toIso8601String(),
  };
  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
    id: j['id'] as String,
    amount: _num(j['amount']),
    isIncome: j['isIncome'] == true,
    category: j['category'] as String? ?? 'Other',
    note: j['note'] as String? ?? '',
    method: j['method'] as String? ?? 'Cash',
    date: _date(j['date']),
  );
}

/// A customer or supplier in the Khata (credit ledger) book.
class KhataParty {
  KhataParty({
    required this.id,
    required this.name,
    this.phone = '',
    this.isSupplier = false,
    this.dueDate,
    DateTime? created,
  }) : created = created ?? DateTime.now();
  final String id;
  String name;
  String phone;
  bool isSupplier;

  /// When the outstanding balance should be settled.
  DateTime? dueDate;
  DateTime created;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'isSupplier': isSupplier,
    'dueDate': dueDate?.toIso8601String(),
    'created': created.toIso8601String(),
  };
  factory KhataParty.fromJson(Map<String, dynamic> j) => KhataParty(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    isSupplier: j['isSupplier'] == true,
    dueDate: j['dueDate'] == null ? null : _date(j['dueDate']),
    created: _date(j['created']),
  );
}

/// One Khata entry. [gave] = "You gave" (they owe you more),
/// otherwise "You got" (they paid you / you owe them).
class KhataEntry {
  KhataEntry({
    required this.id,
    required this.partyId,
    required this.amount,
    required this.gave,
    this.note = '',
    DateTime? date,
  }) : date = date ?? DateTime.now();
  final String id;
  final String partyId;
  double amount;
  bool gave;
  String note;
  DateTime date;

  double get signed => gave ? amount : -amount;

  Map<String, dynamic> toJson() => {
    'id': id,
    'partyId': partyId,
    'amount': amount,
    'gave': gave,
    'note': note,
    'date': date.toIso8601String(),
  };
  factory KhataEntry.fromJson(Map<String, dynamic> j) => KhataEntry(
    id: j['id'] as String,
    partyId: j['partyId'] as String,
    amount: _num(j['amount']),
    gave: j['gave'] == true,
    note: j['note'] as String? ?? '',
    date: _date(j['date']),
  );
}

/// Habit / goal tracker with daily check-ins.
class Habit {
  Habit({
    required this.id,
    required this.name,
    this.color = 0xFF1F2B4D,
    this.icon = 0,
    Set<String>? done,
    DateTime? created,
  }) : done = done ?? {},
       created = created ?? DateTime.now();
  final String id;
  String name;
  int color;
  int icon;

  /// Dates checked off, as yyyy-MM-dd.
  Set<String> done;
  DateTime created;

  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool isDone(DateTime d) => done.contains(key(d));

  /// Consecutive days completed ending today (or yesterday if today
  /// is not done yet).
  int streak([DateTime? now]) {
    var day = DateTime((now ?? DateTime.now()).year, (now ?? DateTime.now()).month, (now ?? DateTime.now()).day);
    if (!isDone(day)) day = day.subtract(const Duration(days: 1));
    var count = 0;
    while (isDone(day)) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'color': color,
    'icon': icon,
    'done': done.toList(),
    'created': created.toIso8601String(),
  };
  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    color: j['color'] as int? ?? 0xFF1F2B4D,
    icon: j['icon'] as int? ?? 0,
    done: Set<String>.from(j['done'] ?? const []),
    created: _date(j['created']),
  );
}

class AppSettings {
  AppSettings({
    this.themeMode = 'system',
    this.seedColor = 0xFF1F2B4D,
    this.pin = '',
    this.currency = 'Rs',
    this.gridView = true,
    this.sort = 'updated',
    this.monthlyBudget = 0,
    this.fontScale = 1.0,
    this.userName = '',
    this.biometric = false,
    this.autoBackup = true,
    this.lastBackup,
    this.lockOnResume = true,
  });
  String themeMode;
  int seedColor;
  String pin;
  String currency;
  bool gridView;
  String sort;
  double monthlyBudget;
  double fontScale;
  String userName;
  bool biometric;
  bool autoBackup;
  DateTime? lastBackup;
  bool lockOnResume;

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode,
    'seedColor': seedColor,
    'pin': pin,
    'currency': currency,
    'gridView': gridView,
    'sort': sort,
    'monthlyBudget': monthlyBudget,
    'fontScale': fontScale,
    'userName': userName,
    'biometric': biometric,
    'autoBackup': autoBackup,
    'lastBackup': lastBackup?.toIso8601String(),
    'lockOnResume': lockOnResume,
  };
  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    themeMode: j['themeMode'] as String? ?? 'system',
    seedColor: j['seedColor'] as int? ?? 0xFF1F2B4D,
    pin: j['pin'] as String? ?? '',
    currency: j['currency'] as String? ?? 'Rs',
    gridView: j['gridView'] != false,
    sort: j['sort'] as String? ?? 'updated',
    monthlyBudget: _num(j['monthlyBudget']),
    fontScale: j['fontScale'] == null ? 1.0 : _num(j['fontScale']),
    userName: j['userName'] as String? ?? '',
    biometric: j['biometric'] == true,
    autoBackup: j['autoBackup'] != false,
    lastBackup: j['lastBackup'] == null ? null : _date(j['lastBackup']),
    lockOnResume: j['lockOnResume'] != false,
  );
}

int countWords(String text) {
  final t = text.trim();
  if (t.isEmpty) return 0;
  return t.split(RegExp(r'\s+')).length;
}

const expenseCategories = [
  'Food',
  'Transport',
  'Shopping',
  'Bills',
  'Rent',
  'Health',
  'Education',
  'Entertainment',
  'Mobile & Internet',
  'Fuel',
  'Family',
  'Charity',
  'Other',
];

const incomeCategories = ['Salary', 'Business', 'Freelance', 'Gift', 'Refund', 'Other'];

const paymentMethods = ['Cash', 'Bank', 'Card', 'JazzCash', 'Easypaisa'];
