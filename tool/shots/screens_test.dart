import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:note_pads_app/app.dart';
import 'package:note_pads_app/models.dart';
import 'package:note_pads_app/screens/doc_editor.dart';
import 'package:note_pads_app/screens/habits_screen.dart';
import 'package:note_pads_app/screens/khata_screen.dart';
import 'package:note_pads_app/screens/note_editor.dart';
import 'package:note_pads_app/screens/sheet_editor.dart';
import 'package:note_pads_app/store.dart';
import 'package:note_pads_app/utils/templates.dart';
import 'package:note_pads_app/widgets/brand.dart';
import 'package:provider/provider.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

AppStore demo() {
  final s = AppStore(MemoryStorage());
  s.settings.userName = 'Muhammad';
  s.settings.onboarded = true;
  s.settings.monthlyBudget = 60000;
  s.labels.addAll(['Work', 'Study', 'Ideas', 'Personal']);
  final now = DateTime.now();
  s.notes.addAll([
    Note(
      id: newId(),
      title: 'Project kickoff',
      body:
          '## Goals\n- Ship **v1.0** this month\n- Collect feedback\n- [x] Design approved\n- [ ] Write release notes',
      color: 6,
      pinned: true,
      labels: ['Work'],
    ),
    Note(
      id: newId(),
      type: NoteType.checklist,
      title: 'Grocery list',
      color: 7,
      items: [
        ChecklistItem(text: 'Milk', done: true),
        ChecklistItem(text: 'Atta 10kg'),
        ChecklistItem(text: 'Eggs', done: true),
        ChecklistItem(text: 'Tea'),
      ],
    ),
    Note(
      id: newId(),
      title: 'App ideas',
      body: 'Quran tracker with *streaks*, kids alphabet tracing, offline dictionary.',
      color: 1,
      labels: ['Ideas'],
      favorite: true,
    ),
    Note(
      id: newId(),
      type: NoteType.voice,
      title: 'Lecture recap',
      body: 'Neural networks, backprop, gradient descent',
      audioPath: '/x.m4a',
      audioSeconds: 194,
      color: 5,
    ),
    Note(
      id: newId(),
      title: 'Exam prep',
      body: '# Data Science\n1. Regression\n2. Classification\n3. Clustering',
      color: 2,
      labels: ['Study'],
      reminder: now.add(const Duration(days: 2)),
    ),
    Note(id: newId(), title: 'Wi-Fi', body: 'Locked', locked: true, color: 8),
  ]);
  s.docs.add(
    Doc(
      id: newId(),
      title: 'Meeting Minutes',
      content: docTemplates[1].split(now).$2.replaceFirst('**Attendees:**  ', '**Attendees:** Ali, Sara, Muhammad  '),
    ),
  );
  final sh = SheetDoc(
    id: newId(),
    title: 'Monthly budget',
    cells: {
      'A1': 'Item',
      'B1': 'Budget',
      'C1': 'Actual',
      'D1': 'Difference',
      'A2': 'Rent',
      'B2': '30000',
      'C2': '30000',
      'D2': '=B2-C2',
      'A3': 'Groceries',
      'B3': '15000',
      'C3': '12500',
      'D3': '=B3-C3',
      'A4': 'Bills',
      'B4': '8000',
      'C4': '9100',
      'D4': '=B4-C4',
      'A5': 'Transport',
      'B5': '6000',
      'C5': '5200',
      'D5': '=B5-C5',
      'A7': 'Total',
      'B7': '=SUM(B2:B5)',
      'C7': '=SUM(C2:C5)',
      'D7': '=SUM(D2:D5)',
    },
  );
  s.sheets.add(sh);
  final d = DateTime(now.year, now.month, now.day, 12);
  s.expenses.addAll([
    Expense(
      id: newId(),
      amount: 120000,
      isIncome: true,
      category: 'Salary',
      method: 'Bank',
      date: d.subtract(const Duration(days: 1)),
    ),
    Expense(id: newId(), amount: 30000, category: 'Rent', method: 'Bank', date: d.subtract(const Duration(days: 1))),
    Expense(id: newId(), amount: 6400, category: 'Food', note: 'Groceries', date: d),
    Expense(id: newId(), amount: 2500, category: 'Fuel', date: d),
    Expense(id: newId(), amount: 3200, category: 'Mobile & Internet', method: 'JazzCash', date: d),
    Expense(id: newId(), amount: 4800, category: 'Shopping', note: 'Shoes', method: 'Card', date: d),
  ]);
  for (var m = 1; m <= 5; m++) {
    s.expenses.add(
      Expense(id: newId(), amount: 30000.0 + m * 4000, category: 'Bills', date: DateTime(now.year, now.month - m, 10)),
    );
  }
  final p1 = KhataParty(id: newId(), name: 'Ahmed Traders', phone: '0300 1234567');
  final p2 = KhataParty(id: newId(), name: 'Bilal Store');
  s.parties.addAll([p1, p2]);
  s.khata.addAll([
    KhataEntry(
      id: newId(),
      partyId: p1.id,
      amount: 15000,
      gave: true,
      note: 'Mobile accessories',
      date: d.subtract(const Duration(days: 6)),
    ),
    KhataEntry(
      id: newId(),
      partyId: p1.id,
      amount: 5000,
      gave: false,
      note: 'Cash received',
      date: d.subtract(const Duration(days: 2)),
    ),
    KhataEntry(id: newId(), partyId: p1.id, amount: 2500, gave: true, note: 'Chargers x5', date: d),
    KhataEntry(id: newId(), partyId: p2.id, amount: 4000, gave: false, note: 'Advance', date: d),
  ]);
  final h1 = Habit(id: newId(), name: 'Read 10 pages', color: 0xFF4F46E5);
  final h2 = Habit(id: newId(), name: 'Walk 30 min', color: 0xFF10B981);
  for (var i = 0; i < 30; i++) {
    if (i % 4 != 3) h1.done.add(Habit.key(d.subtract(Duration(days: i))));
    if (i % 3 != 2) h2.done.add(Habit.key(d.subtract(Duration(days: i + 1))));
  }
  s.habits.addAll([h1, h2]);
  return s;
}

void main() {
  setUpAll(() async {
    const dir = '/tmp/flutter/bin/cache/artifacts/material_fonts';
    await _font('Roboto', [
      '$dir/Roboto-Regular.ttf',
      '$dir/Roboto-Medium.ttf',
      '$dir/Roboto-Bold.ttf',
      '$dir/Roboto-Black.ttf',
    ]);
    await _font('MaterialIcons', ['$dir/MaterialIcons-Regular.otf']);
    const a = 'assets/fonts';
    await _font('Manrope', [
      '$a/Manrope-Regular.ttf',
      '$a/Manrope-Medium.ttf',
      '$a/Manrope-SemiBold.ttf',
      '$a/Manrope-Bold.ttf',
      '$a/Manrope-ExtraBold.ttf',
    ]);
    await _font('DMSerifDisplay', ['$a/DMSerifDisplay-Regular.ttf']);
  });

  Future<AppStore> boot(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    final s = demo();
    await t.pumpWidget(ChangeNotifierProvider.value(value: s, child: const NotePadsApp()));
    await t.pumpAndSettle();
    return s;
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
  }

  Future<void> open(WidgetTester t, Widget page) async {
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute(builder: (_) => page));
    await t.pumpAndSettle();
  }

  testWidgets('1 dashboard', (t) async {
    await boot(t);
    await shot(t, '1_dashboard');
  });
  testWidgets('2 notes', (t) async {
    await boot(t);
    await t.tap(find.descendant(of: find.byType(QalamNavBar), matching: find.text('Notes')));
    await shot(t, '2_notes');
  });
  testWidgets('3 note editor', (t) async {
    final s = await boot(t);
    await open(t, NoteEditor(note: s.notes.first));
    await shot(t, '3_note');
  });
  testWidgets('4 doc', (t) async {
    final s = await boot(t);
    await open(t, DocEditor(doc: s.docs.first));
    await shot(t, '4_doc');
  });
  testWidgets('5 sheet', (t) async {
    final s = await boot(t);
    await open(t, SheetEditor(sheet: s.sheets.first));
    await shot(t, '5_sheet');
  });
  testWidgets('6 money', (t) async {
    await boot(t);
    await t.tap(find.descendant(of: find.byType(QalamNavBar), matching: find.text('Money')));
    await shot(t, '6_expenses');
  });
  testWidgets('7 khata', (t) async {
    final s = await boot(t);
    await open(t, PartyScreen(party: s.parties.first));
    await shot(t, '7_khata');
  });
  testWidgets('9 create sheet', (t) async {
    await boot(t);
    await t.tap(find.bySemanticsLabel('Create'));
    await shot(t, '9_create');
  });
  testWidgets('10 dark', (t) async {
    final s = await boot(t);
    s.settings.themeMode = 'dark';
    s.changed();
    await shot(t, '10_dark');
    await t.pump(const Duration(seconds: 1));
  });
  testWidgets('11 dark create', (t) async {
    final s = await boot(t);
    s.settings.themeMode = 'dark';
    s.changed();
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.bySemanticsLabel('Create'));
    await shot(t, '11_dark_create');
  });
  Future<void> fresh(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 2.75;
    final s = AppStore(MemoryStorage());
    await t.pumpWidget(ChangeNotifierProvider.value(value: s, child: const NotePadsApp()));
  }

  testWidgets('12 splash', (t) async {
    await fresh(t);
    await t.pump(const Duration(milliseconds: 1700));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/12_splash.png'));
    await t.pumpAndSettle();
  });
  for (var i = 0; i < 3; i++) {
    testWidgets('13 onboarding ${i + 1}', (t) async {
      await fresh(t);
      await t.pumpAndSettle();
      for (var k = 0; k < i; k++) {
        await t.tap(find.text('Next'));
        await t.pumpAndSettle();
      }
      await shot(t, '13_onboarding_${i + 1}');
    });
  }
  testWidgets('8 habits', (t) async {
    await boot(t);
    await open(t, const HabitsScreen());
    await shot(t, '8_habits');
  });
}
