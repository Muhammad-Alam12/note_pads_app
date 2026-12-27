import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets/common.dart';

/// Habit & goal tracker with weekly check-ins, streaks and a 5-week heatmap.
class HabitsScreen extends StatelessWidget {
  const HabitsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final store = context.read<AppStore>();
    final name = TextEditingController();
    var color = accentChoices.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('New habit'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(hintText: 'e.g. Read 10 pages, Namaz on time, Walk'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in accentChoices)
                    GestureDetector(
                      onTap: () => set(() => color = c),
                      child: CircleAvatar(
                        radius: 15,
                        backgroundColor: Color(c),
                        child: color == c ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) store.addHabit(name.text, color);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final today = DateTime.now();
    final days = List.generate(7, (i) => DateTime(today.year, today.month, today.day).subtract(Duration(days: 6 - i)));
    final doneToday = store.habits.where((h) => h.isDone(today)).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Habit tracker')),
      body: store.habits.isEmpty
          ? const EmptyState(
              icon: Icons.track_changes,
              title: 'Build better habits',
              subtitle: 'Track daily goals like reading, exercise or prayers and keep your streak alive.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 56,
                          height: 56,
                          child: CircularProgressIndicator(
                            value: store.habits.isEmpty ? 0 : doneToday / store.habits.length,
                            strokeWidth: 7,
                            backgroundColor: cs.surfaceContainerHighest,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Today: $doneToday of ${store.habits.length} done',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                DateFormat('EEEE, d MMMM').format(today),
                                style: TextStyle(color: cs.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final h in store.habits)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(color: Color(h.color), shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(h.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              ),
                              Text('🔥 ${h.streak()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'rename') {
                                    final n = await promptText(context, 'Rename habit', initial: h.name);
                                    if (n != null && n.trim().isNotEmpty) {
                                      h.name = n.trim();
                                      store.changed();
                                    }
                                  } else if (await confirm(
                                    context,
                                    'Delete "${h.name}"?',
                                    'Its history will be removed.',
                                  )) {
                                    store.deleteHabit(h);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(value: 'rename', child: Text('Rename')),
                                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final d in days)
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => store.toggleHabit(h, d),
                                    child: Column(
                                      children: [
                                        Text(
                                          DateFormat('E').format(d).substring(0, 2),
                                          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                                        ),
                                        const SizedBox(height: 4),
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            color: h.isDone(d) ? Color(h.color) : Colors.transparent,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Color(h.color), width: 2),
                                          ),
                                          child: h.isDone(d)
                                              ? const Icon(Icons.check, size: 18, color: Colors.white)
                                              : Center(child: Text('${d.day}', style: const TextStyle(fontSize: 12))),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _Heatmap(habit: h),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => _add(context),
        icon: const Icon(Icons.add),
        label: const Text('Habit'),
      ),
    );
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.habit});
  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 34));
    final total = List.generate(35, (i) => start.add(Duration(days: i))).where(habit.isDone).length;
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 3,
            runSpacing: 3,
            children: [
              for (var i = 0; i < 35; i++)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: habit.isDone(start.add(Duration(days: i)))
                        ? Color(habit.color)
                        : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Text(
            '$total/35 days',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
