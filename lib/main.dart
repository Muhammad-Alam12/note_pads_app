import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'services/reminder_service.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(FileStorage());
  await store.load();
  ReminderService.init();
  runApp(ChangeNotifierProvider.value(value: store, child: const NotePadsApp()));
}
