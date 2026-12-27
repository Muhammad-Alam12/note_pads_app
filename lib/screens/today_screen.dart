import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../store.dart';
import '../services/ad_service.dart';
import '../utils/format.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'habits_screen.dart';
import 'khata_screen.dart';
import 'nav.dart';

/// One agenda for a day: reminders, habits, khata dues and bills, with a
/// month calendar on top.
class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _AgendaItem {
  _AgendaItem(this.icon, this.color, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

class _TodayScreenState extends State<TodayScreen> {
  DateTime _day = DateTime.now();
  late DateTime _month = DateTime(_day.year, _day.month);

  List<_AgendaItem> _items(AppStore store, DateTime day) {
    final cur = store.settings.currency;
    final out = <_AgendaItem>[];
    for (final n in store.activeNotes.where((n) => n.reminder != null && _same(n.reminder!, day))) {
      out.add(
        _AgendaItem(
          Icons.alarm_rounded,
          Qalam.saffron,
          n.title.isEmpty ? 'Reminder' : n.title,
          DateFormat('h:mm a').format(n.reminder!),
          () => openNote(context, n),
        ),
      );
    }
    for (final p in store.parties.where((p) => p.dueDate != null && _same(p.dueDate!, day))) {
      final bal = store.balanceFor(p.id);
      if (bal == 0) continue;
      out.add(
        _AgendaItem(
          Icons.menu_book_rounded,
          bal > 0 ? Qalam.leaf : Qalam.clay,
          'Khata due: ${p.name}',
          bal > 0 ? 'Collect ${money(bal, cur)}' : 'Pay ${money(-bal, cur)}',
          () => push(context, PartyScreen(party: p)),
        ),
      );
    }
    for (final e in store.expenses.where((e) => e.repeats && e.nextDue != null)) {
      var d = e.nextDue!;
      var guard = 0;
      while (d.isBefore(DateTime(day.year, day.month, day.day)) && guard++ < 400) {
        d = e.advance(d);
      }
      if (_same(d, day)) {
        out.add(
          _AgendaItem(
            e.isIncome ? Icons.south_west : Icons.receipt_long_rounded,
            e.isIncome ? Qalam.leaf : Qalam.clay,
            '${e.isIncome ? 'Income' : 'Bill'}: ${e.note.isEmpty ? e.category : e.note}',
            '${money(e.amount, cur)} · repeats ${e.repeat}',
            () {},
          ),
        );
      }
    }
    if (!day.isAfter(DateTime.now()) || _same(day, DateTime.now())) {
      for (final h in store.habits) {
        out.add(
          _AgendaItem(
            h.isDone(day) ? Icons.check_circle : Icons.radio_button_unchecked,
            Color(h.color),
            h.name,
            h.isDone(day) ? 'Done' : (h.perWeek > 0 ? '${h.perWeek}× a week goal' : 'Tap to mark done'),
            () => store.toggleHabit(h, day),
          ),
        );
      }
    }
    return out;
  }

  bool _hasEvents(AppStore store, DateTime d) =>
      store.activeNotes.any((n) => n.reminder != null && _same(n.reminder!, d)) ||
      store.parties.any((p) => p.dueDate != null && _same(p.dueDate!, d) && store.balanceFor(p.id) != 0);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday - 1;
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final items = _items(store, _day);
    final overdue = store.parties.where((p) {
      final d = p.dueDate;
      return d != null &&
          d.isBefore(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day)) &&
          store.balanceFor(p.id) != 0;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Today & calendar')),
      bottomNavigationBar: const AdBanner(AdSlot.bannerHabits),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
        children: [
          PaperCard(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        DateFormat('MMMM yyyy').format(_month),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontFamily: Qalam.serif, fontSize: 20),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                Row(
                  children: [
                    for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                      Expanded(
                        child: Center(
                          child: Text(d, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                GridView.count(
                  crossAxisCount: 7,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (var i = 0; i < lead; i++) const SizedBox(),
                    for (var d = 1; d <= daysIn; d++)
                      Builder(
                        builder: (_) {
                          final date = DateTime(_month.year, _month.month, d);
                          final sel = _same(date, _day);
                          final today = _same(date, DateTime.now());
                          return InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => setState(() => _day = date),
                            child: Container(
                              margin: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: sel ? Qalam.ink : null,
                                border: today && !sel ? Border.all(color: Qalam.saffron, width: 2) : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$d',
                                    style: TextStyle(fontWeight: FontWeight.w700, color: sel ? Colors.white : null),
                                  ),
                                  if (_hasEvents(store, date))
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: const BoxDecoration(color: Qalam.saffron, shape: BoxShape.circle),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (overdue.isNotEmpty) ...[
            const SectionTitle('Overdue khata'),
            for (final p in overdue)
              PaperCard(
                spine: Qalam.clay,
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.warning_amber_rounded, color: Qalam.clay),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Due ${shortDate(p.dueDate!)}'),
                  trailing: Text(
                    money(store.balanceFor(p.id).abs(), store.settings.currency),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onTap: () => push(context, PartyScreen(party: p)),
                ),
              ),
          ],
          SectionTitle(
            _same(_day, DateTime.now()) ? 'Today' : DateFormat('EEEE, d MMMM').format(_day),
            trailing: TextButton(onPressed: () => push(context, const HabitsScreen()), child: const Text('Habits')),
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: EmptyState(icon: Icons.event_available, title: 'Nothing planned', subtitle: 'A free day.'),
            ),
          for (final it in items)
            PaperCard(
              spine: it.color,
              padding: EdgeInsets.zero,
              onTap: it.onTap,
              child: ListTile(
                leading: Icon(it.icon, color: it.color),
                title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(it.subtitle),
              ),
            ),
        ],
      ),
    );
  }
}
