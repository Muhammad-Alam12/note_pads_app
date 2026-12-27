import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/ad_service.dart';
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
      bottomNavigationBar: const AdBanner(AdSlot.bannerHabits),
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
                for (final (i, h) in _sorted(store.habits).indexed) ...[
                  if (h.group.isNotEmpty && (i == 0 || _sorted(store.habits)[i - 1].group != h.group))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 14, 6, 4),
                      child: Text(
                        h.group.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                          color: cs.primary,
                        ),
                      ),
                    ),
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
                              Text(
                                h.perWeek > 0
                                    ? '${_fmt(h.weekCount())}/${h.perWeek} this week · 🔥 ${h.weekStreak()}w'
                                    : '🔥 ${h.streak()}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'target') {
                                    final t = await showModalBottomSheet<int>(
                                      context: context,
                                      showDragHandle: true,
                                      builder: (ctx) => SafeArea(
                                        child: Wrap(
                                          children: [
                                            for (final n in [0, 1, 2, 3, 4, 5, 6])
                                              ListTile(
                                                title: Text(n == 0 ? 'Every day' : '$n times a week'),
                                                trailing: h.perWeek == n ? const Icon(Icons.check) : null,
                                                onTap: () => Navigator.pop(ctx, n),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                    if (t != null) {
                                      h.perWeek = t;
                                      store.changed();
                                    }
                                    return;
                                  }
                                  if (v == 'group') {
                                    if (!context.mounted) return;
                                    final g = await promptText(
                                      context,
                                      'Group',
                                      initial: h.group,
                                      hint: 'e.g. Health, Deen, Study (blank = none)',
                                    );
                                    if (g != null) {
                                      h.group = g.trim();
                                      store.changed();
                                    }
                                    return;
                                  }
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
                                  PopupMenuItem(value: 'target', child: Text('Goal: daily or N per week')),
                                  PopupMenuItem(value: 'group', child: Text('Group')),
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
                                    onLongPress: () => _dayMenu(context, store, h, d),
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
                                            color: h.isDone(d)
                                                ? Color(h.color)
                                                : h.isPartial(d)
                                                ? Color(h.color).withValues(alpha: 0.4)
                                                : Colors.transparent,
                                            shape: BoxShape.circle,
                                            border: Border.all(color: Color(h.color), width: 2),
                                          ),
                                          child: h.isDone(d)
                                              ? const Icon(Icons.check, size: 18, color: Colors.white)
                                              : h.isPartial(d)
                                              ? const Icon(Icons.contrast, size: 16, color: Colors.white)
                                              : h.isSkipped(d)
                                              ? Icon(Icons.remove, size: 16, color: Color(h.color))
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

List<Habit> _sorted(List<Habit> list) {
  final out = List.of(list);
  // Ungrouped first, then groups alphabetically; stable within a group.
  final idx = {for (var i = 0; i < list.length; i++) list[i]: i};
  out.sort((a, b) {
    final c = (a.group.isEmpty ? '' : 'z${a.group.toLowerCase()}').compareTo(
      b.group.isEmpty ? '' : 'z${b.group.toLowerCase()}',
    );
    return c != 0 ? c : idx[a]!.compareTo(idx[b]!);
  });
  return out;
}

String _fmt(double v) => v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Long-press on a day: done / partly / skipped with reason / clear.
Future<void> _dayMenu(BuildContext context, AppStore store, Habit h, DateTime d) async {
  final k = Habit.key(d);
  final v = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${h.name} · ${DateFormat('EEE d MMM').format(d)}'),
          if (h.skipped[k] != null && h.skipped[k]!.isNotEmpty)
            Padding(padding: const EdgeInsets.all(8), child: Text('Reason: ${h.skipped[k]}')),
          ListTile(
            leading: const Icon(Icons.check_circle),
            title: const Text('Done'),
            onTap: () => Navigator.pop(ctx, 'done'),
          ),
          ListTile(
            leading: const Icon(Icons.contrast),
            title: const Text('Partly done'),
            onTap: () => Navigator.pop(ctx, 'partial'),
          ),
          ListTile(
            leading: const Icon(Icons.do_not_disturb_on_outlined),
            title: const Text('Skip (keeps streak) with reason'),
            onTap: () => Navigator.pop(ctx, 'skip'),
          ),
          ListTile(
            leading: const Icon(Icons.clear),
            title: const Text('Clear'),
            onTap: () => Navigator.pop(ctx, 'clear'),
          ),
        ],
      ),
    ),
  );
  if (v == null) return;
  String? reason;
  if (v == 'skip') {
    if (!context.mounted) return;
    reason = await promptText(context, 'Why skip?', hint: 'e.g. sick, travelling, rest day');
    if (reason == null) return;
  }
  h.done.remove(k);
  h.partial.remove(k);
  h.skipped.remove(k);
  switch (v) {
    case 'done':
      h.done.add(k);
    case 'partial':
      h.partial.add(k);
    case 'skip':
      h.skipped[k] = reason!.trim();
  }
  store.changed();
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
