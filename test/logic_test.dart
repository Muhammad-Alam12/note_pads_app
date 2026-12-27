import 'package:flutter_test/flutter_test.dart';
import 'package:note_pads_app/models.dart';
import 'package:note_pads_app/screens/sheet_editor.dart' show parseCsv;
import 'package:note_pads_app/services/export_service.dart';
import 'package:note_pads_app/store.dart';
import 'package:note_pads_app/utils/formula.dart';
import 'package:note_pads_app/utils/markdown.dart';

void main() {
  group('FormulaEngine', () {
    final cells = {
      'A1': '10',
      'A2': '20',
      'A3': '30',
      'B1': '=SUM(A1:A3)',
      'B2': '=AVG(A1:A3)',
      'B3': '=A1*2+A2/4',
      'C1': '=MAX(A1:A3)-MIN(A1:A3)',
      'C2': '=B1/0',
      'C3': '=C3+1',
      'D1': '=IF(A1>5,1,0)',
      'D2': '=ROUND(10/3,2)',
      'D3': 'hello',
      'D4': '=COUNT(A1:D3)',
      'E1': '=2^3',
      'E2': '=50%',
      'E3': '=-(A1+A2)',
      'E4': '=FOO(1)',
    };
    final e = FormulaEngine(cells);
    test('basic functions', () {
      expect(e.display('B1'), '60');
      expect(e.display('B2'), '20');
      expect(e.display('B3'), '25');
      expect(e.display('C1'), '20');
      expect(e.display('D1'), '1');
      expect(e.display('D2'), '3.33');
      expect(e.display('E1'), '8');
      expect(e.display('E2'), '0.5');
      expect(e.display('E3'), '-30');
    });
    test('errors', () {
      expect(e.display('C2'), '#DIV/0!');
      expect(e.display('C3'), '#CYCLE!');
      expect(e.display('E4'), '#NAME?');
      expect(e.display('D3'), 'hello');
    });
    test('column names', () {
      expect(FormulaEngine.colName(0), 'A');
      expect(FormulaEngine.colName(25), 'Z');
      expect(FormulaEngine.colName(26), 'AA');
      expect(FormulaEngine.colIndex('AB'), 27);
      expect(FormulaEngine.parseRef('C12'), (11, 2));
    });
  });

  group('Markdown', () {
    test('blocks', () {
      final b = parseMarkdown(
        '# Title\n- item\n1. one\n- [x] done\n> quote\n---\n| a | b |\n|---|---|\n| 1 | 2 |\ntext',
      );
      expect(b.map((x) => x.kind).toList(), [
        BlockKind.h1,
        BlockKind.bullet,
        BlockKind.numbered,
        BlockKind.check,
        BlockKind.quote,
        BlockKind.rule,
        BlockKind.table,
        BlockKind.paragraph,
      ]);
      expect(b[3].checked, true);
      expect(b[6].rows, [
        ['a', 'b'],
        ['1', '2'],
      ]);
    });
    test('inline', () {
      final s = parseInline('a **b** *c* __d__ ~~e~~ `f`');
      expect(s.where((x) => x.bold).single.text, 'b');
      expect(s.where((x) => x.italic).single.text, 'c');
      expect(s.where((x) => x.underline).single.text, 'd');
      expect(s.where((x) => x.strike).single.text, 'e');
      expect(s.where((x) => x.code).single.text, 'f');
    });
    test('plain + html', () {
      expect(markdownToPlain('## Hi\n- [ ] x'), 'Hi\n☐ x');
      expect(ExportService.markdownToHtml('T', '**b**'), contains('<b>b</b>'));
    });
  });

  test('CSV round trip', () {
    final rows = [
      ['a', 'b,c', 'd"e'],
      ['1', '2', ''],
    ];
    expect(parseCsv(ExportService.toCsv(rows)), rows);
  });

  group('AppStore', () {
    test('notes, khata, expenses, habits persist', () async {
      final storage = MemoryStorage();
      final s = AppStore(storage);
      await s.load();
      final n = s.createNote(title: 'Groceries', body: 'milk');
      s.createNote(type: NoteType.checklist, title: 'Todo');
      n.pinned = true;
      expect(s.queryNotes().first.title, 'Groceries');
      expect(s.queryNotes(search: 'milk').length, 1);
      s.trashNote(n);
      expect(s.activeNotes.length, 1);
      expect(s.trashedNotes.length, 1);

      final p = s.addParty('Ahmed');
      s.addKhataEntry(KhataEntry(id: newId(), partyId: p.id, amount: 500, gave: true));
      s.addKhataEntry(KhataEntry(id: newId(), partyId: p.id, amount: 200, gave: false));
      expect(s.balanceFor(p.id), 300);
      expect(s.totalToReceive, 300);

      s.addExpense(Expense(id: newId(), amount: 1000, isIncome: true, category: 'Salary'));
      s.addExpense(Expense(id: newId(), amount: 250, category: 'Food'));
      final month = s.expensesInMonth(DateTime.now());
      expect(s.totalIncome(month), 1000);
      expect(s.totalSpent(month), 250);
      expect(s.spendByCategory(month), {'Food': 250.0});

      final h = s.addHabit('Read', 0xFF000000);
      s.toggleHabit(h, DateTime.now());
      s.toggleHabit(h, DateTime.now().subtract(const Duration(days: 1)));
      expect(h.streak(), 2);

      await s.flush();
      final s2 = AppStore(storage);
      await s2.load();
      expect(s2.notes.length, 2);
      expect(s2.balanceFor(p.id), 300);
      expect(s2.expenses.length, 2);
      expect(s2.habits.single.streak(), 2);
      expect(s2.searchAll('ahmed').single.kind, 'Khata');
    });
  });

  test('private notes are hidden from normal lists and fields round-trip', () {
    final store = AppStore(MemoryStorage());
    final a = store.createNote(title: 'Public');
    final b = store.createNote(title: 'Secret');
    b.hidden = true;
    expect(store.activeNotes.map((n) => n.title), ['Public']);
    expect(store.privateNotes.single.title, 'Secret');
    expect(store.queryNotes(search: 'secret'), isEmpty);
    final copy = Note.fromJson(b.toJson());
    expect(copy.hidden, true);
    expect(a.hidden, false);
    final p = KhataParty(id: 'p', name: 'Ali', dueDate: DateTime(2027, 1, 5));
    expect(KhataParty.fromJson(p.toJson()).dueDate, DateTime(2027, 1, 5));
    final s = AppSettings(biometric: true, lastBackup: DateTime(2026, 12, 27));
    final s2 = AppSettings.fromJson(s.toJson());
    expect(s2.biometric, true);
    expect(s2.autoBackup, true);
    expect(s2.lastBackup, DateTime(2026, 12, 27));
  });
}
