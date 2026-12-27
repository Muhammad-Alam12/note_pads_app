import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:note_pads_app/app.dart';
import 'package:note_pads_app/store.dart';
import 'package:note_pads_app/widgets/brand.dart';
import 'package:provider/provider.dart';

Future<AppStore> _pump(WidgetTester tester) async {
  final store = AppStore(MemoryStorage());
  await store.load();
  store.settings.onboarded = true;
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NotePadsApp()));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('dashboard and tabs render', (tester) async {
    await _pump(tester);
    expect(find.text('Your desk'), findsOneWidget);
    for (final tab in ['Notes', 'Docs', 'Money', 'Home']) {
      await tester.tap(find.descendant(of: find.byType(QalamNavBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Back up everything'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Back up everything'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('create a text note', (tester) async {
    final store = await _pump(tester);
    await tester.tap(find.text('Note').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Meeting');
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.notes.single.title, 'Meeting');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('first launch: splash, onboarding with name, then desk', (tester) async {
    final store = AppStore(MemoryStorage());
    await store.load();
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NotePadsApp()));
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('NotePads Pro'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.textContaining('One notebook'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Ayesha');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(store.settings.onboarded, true);
    expect(store.settings.userName, 'Ayesha');
    expect(find.text('Your desk'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('lock screen blocks until PIN', (tester) async {
    final store = AppStore(
      MemoryStorage({
        'settings': {'pin': '1234'},
      }),
    );
    await store.load();
    await tester.pumpWidget(ChangeNotifierProvider.value(value: store, child: const NotePadsApp()));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Your desk'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
