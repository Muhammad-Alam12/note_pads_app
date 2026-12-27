import '../store.dart';
import '../utils/format.dart';
import 'share_intent_service.dart';

/// Sends a small summary to the home-screen widget.
class WidgetService {
  static Future<void> push(AppStore s) async {
    final now = DateTime.now();
    final spent = s.totalSpent(s.expensesInMonth(now));
    final habits = s.habits;
    final done = habits.where((h) => h.isDone(now)).length;
    final recent = s.queryNotes(sort: 'updated').where((n) => !n.locked).take(1).toList();
    final parts = <String>[
      if (habits.isNotEmpty) 'Habits $done/${habits.length}',
      'Spent ${money(spent, s.settings.currency)} this month',
    ];
    await ShareIntentService.updateWidget({
      'title': s.settings.userName.isEmpty ? 'NotePads Pro' : 'Hi ${s.settings.userName}',
      'line1': parts.join(' · '),
      'line2': recent.isEmpty
          ? ''
          : '✎ ${recent.first.title.isEmpty ? recent.first.plainText.split('\n').first : recent.first.title}',
    });
  }
}
