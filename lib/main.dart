import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'services/backup_service.dart';
import 'services/reminder_service.dart';
import 'services/speech_service.dart';
import 'services/widget_service.dart';
import 'store.dart';
import 'services/ad_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(FileStorage());
  await store.load();
  store.postRecurring();
  SpeechService.defaultLocale = store.settings.speechLocale.isEmpty ? null : store.settings.speechLocale;
  ReminderService.init();
  BackupService.run(store);
  WidgetService.push(store);
  // Bill reminders for repeating expenses (9 AM on the next due day).
  for (final e in store.expenses.where((e) => e.repeats && !e.isIncome && e.nextDue != null)) {
    final d = e.nextDue!;
    final at = DateTime(d.year, d.month, d.day, 9);
    if (at.isAfter(DateTime.now())) {
      ReminderService.schedule(
        'rec_${e.id}',
        'Bill due: ${e.category}',
        '${e.note.isEmpty ? e.category : e.note} today',
        at,
      );
    }
  }
  runApp(ChangeNotifierProvider.value(value: store, child: const NotePadsApp()));
  // Firebase Remote Config + AdMob start after the first frame, so they can
  // never stop the app from opening.
  AdService.init(store.settings);
}
