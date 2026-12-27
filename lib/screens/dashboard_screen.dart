import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'habits_screen.dart';
import 'nav.dart';
import 'notes_screen.dart';
import 'search_screen.dart';
import 'sheets_screen.dart';
import 'doc_editor.dart';
import 'sheet_editor.dart';
import 'khata_screen.dart';
import 'expenses_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onOpenTab});
  final void Function(int) onOpenTab;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final s = store.settings;
    final notes = store.activeNotes;
    final month = store.expensesInMonth(DateTime.now());
    final spent = store.totalSpent(month);
    final income = store.totalIncome(month);
    final upcoming = notes.where((n) => n.reminder != null && n.reminder!.isAfter(DateTime.now())).toList()
      ..sort((a, b) => a.reminder!.compareTo(b.reminder!));
    final recent = store.queryNotes(sort: 'updated').take(6).toList();

    final quick = [
      (Icons.edit_note, 'Note', () => newNote(context, NoteType.text)),
      (Icons.checklist, 'List', () => newNote(context, NoteType.checklist)),
      (Icons.mic, 'Voice', () => newNote(context, NoteType.voice)),
      (Icons.draw, 'Sketch', () => newNote(context, NoteType.sketch)),
      (Icons.description, 'Doc', () => push(context, DocEditor(doc: store.createDoc()))),
      (Icons.grid_on, 'Sheet', () => push(context, SheetEditor(sheet: store.createSheet()))),
    ];

    final modules = [
      (
        Icons.sticky_note_2,
        'Notes',
        '${notes.where((n) => n.type == NoteType.text).length}',
        const Color(0xFF4F46E5),
        () => onOpenTab(1),
      ),
      (
        Icons.checklist_rtl,
        'Checklists',
        '${notes.where((n) => n.type == NoteType.checklist).length}',
        const Color(0xFF10B981),
        () => push(context, const NotesScreen(fixedType: NoteType.checklist)),
      ),
      (
        Icons.graphic_eq,
        'Voice notes',
        '${notes.where((n) => n.type == NoteType.voice).length}',
        const Color(0xFFEF4444),
        () => push(context, const NotesScreen(fixedType: NoteType.voice)),
      ),
      (
        Icons.brush,
        'Sketches',
        '${notes.where((n) => n.type == NoteType.sketch).length}',
        const Color(0xFFEC4899),
        () => push(context, const NotesScreen(fixedType: NoteType.sketch)),
      ),
      (Icons.description, 'Documents', '${store.docs.length}', const Color(0xFF0EA5E9), () => onOpenTab(2)),
      (
        Icons.table_chart,
        'Sheets',
        '${store.sheets.length}',
        const Color(0xFF16A34A),
        () => push(context, const SheetsScreen()),
      ),
      (
        Icons.receipt_long,
        'Expenses',
        money(spent, s.currency),
        const Color(0xFFF59E0B),
        () => push(context, const ExpensesScreen()),
      ),
      (
        Icons.menu_book,
        'Khata',
        '${store.parties.length} parties',
        const Color(0xFF8B5CF6),
        () => push(context, const KhataScreen()),
      ),
      (
        Icons.track_changes,
        'Habits',
        '${store.habits.length}',
        const Color(0xFF14B8A6),
        () => push(context, const HabitsScreen()),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_greeting()}${s.userName.isEmpty ? '' : ', ${s.userName}'}',
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          Text(
                            'NotePads Pro',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () => push(context, const SearchScreen()),
                      icon: const Icon(Icons.search),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () => push(context, const SearchScreen()),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: cs.onSurfaceVariant),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Search notes, docs, sheets, khata…',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SectionTitle('Quick create')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final q in quick)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: q.$3,
                          child: Container(
                            width: 76,
                            decoration: BoxDecoration(
                              color: cs.primaryContainer.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(q.$1, color: cs.onPrimaryContainer, size: 28),
                                const SizedBox(height: 6),
                                Text(
                                  q.$2,
                                  style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Card(
                  color: cs.primary,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => onOpenTab(3),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'This month · ${monthLabel(DateTime.now())}',
                            style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.85)),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            money(income - spent, s.currency),
                            style: TextStyle(color: cs.onPrimary, fontSize: 28, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              _pill(context, Icons.south_west, 'In ${money(income, s.currency)}'),
                              const SizedBox(width: 8),
                              _pill(context, Icons.north_east, 'Out ${money(spent, s.currency)}'),
                            ],
                          ),
                          if (s.monthlyBudget > 0) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: (spent / s.monthlyBudget).clamp(0, 1).toDouble(),
                                minHeight: 8,
                                backgroundColor: cs.onPrimary.withValues(alpha: 0.25),
                                color: spent > s.monthlyBudget ? Colors.orangeAccent : cs.onPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Budget ${money(s.monthlyBudget, s.currency)} · ${(spent / s.monthlyBudget * 100).toStringAsFixed(0)}% used',
                              style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.85), fontSize: 12),
                            ),
                          ],
                          if (store.parties.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Khata: to get ${money(store.totalToReceive, s.currency)} · to give ${money(store.totalToPay, s.currency)}',
                              style: TextStyle(color: cs.onPrimary.withValues(alpha: 0.9), fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SectionTitle('Everything')),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              sliver: SliverGrid.count(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 0.95,
                children: [
                  for (final m in modules)
                    Card(
                      margin: EdgeInsets.zero,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: m.$5,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: m.$4.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(m.$1, color: m.$4),
                              ),
                              const Spacer(),
                              Text(
                                m.$2,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                m.$3,
                                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (store.habits.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: SectionTitle(
                  'Today\'s habits',
                  trailing: TextButton(onPressed: () => push(context, const HabitsScreen()), child: const Text('All')),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final h in store.habits)
                        FilterChip(
                          selected: h.isDone(DateTime.now()),
                          label: Text('${h.name} · ${h.streak()}🔥'),
                          onSelected: (_) => store.toggleHabit(h, DateTime.now()),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (upcoming.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SectionTitle('Upcoming reminders')),
              SliverList.list(
                children: [
                  for (final n in upcoming.take(3))
                    ListTile(
                      leading: const Icon(Icons.alarm),
                      title: Text(n.title.isEmpty ? 'Untitled' : n.title),
                      subtitle: Text(dateTime(n.reminder!)),
                      onTap: () => openNote(context, n),
                    ),
                ],
              ),
            ],
            SliverToBoxAdapter(
              child: SectionTitle(
                'Recent notes',
                trailing: TextButton(onPressed: () => onOpenTab(1), child: const Text('See all')),
              ),
            ),
            if (recent.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: EmptyState(
                    icon: Icons.note_add_outlined,
                    title: 'No notes yet',
                    subtitle: 'Tap Note above to write your first one.',
                  ),
                ),
              )
            else
              SliverList.list(
                children: [
                  for (final n in recent)
                    ListTile(
                      leading: Icon(_typeIcon(n.type)),
                      title: Text(n.title.isEmpty ? 'Untitled' : n.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        n.locked ? '🔒 Locked' : n.plainText.replaceAll('\n', ' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(relative(n.updated), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                      onTap: () => openNote(context, n),
                    ),
                ],
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _pill(BuildContext context, IconData icon, String text) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: cs.onPrimary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onPrimary),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: cs.onPrimary, fontSize: 12)),
        ],
      ),
    );
  }
}

IconData _typeIcon(NoteType t) => switch (t) {
  NoteType.checklist => Icons.checklist,
  NoteType.voice => Icons.mic,
  NoteType.sketch => Icons.brush,
  _ => Icons.notes,
};

IconData noteTypeIcon(NoteType t) => _typeIcon(t);
