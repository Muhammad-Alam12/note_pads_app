import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'doc_editor.dart';
import 'expenses_screen.dart';
import 'habits_screen.dart';
import 'khata_screen.dart';
import 'nav.dart';
import 'notes_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'sheet_editor.dart';
import 'sheets_screen.dart';
import 'today_screen.dart';
import '../services/ad_service.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onOpenTab});
  final void Function(int) onOpenTab;

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Late night';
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
    final recent = store.queryNotes(sort: 'updated').take(4).toList();

    final quick = <(IconData, String, Color, VoidCallback)>[
      (Icons.edit_note_rounded, 'Note', Qalam.ink, () => newNote(context, NoteType.text)),
      (Icons.checklist_rounded, 'List', Qalam.leaf, () => newNote(context, NoteType.checklist)),
      (Icons.mic_rounded, 'Voice', Qalam.clay, () => newNote(context, NoteType.voice)),
      (Icons.gesture_rounded, 'Sketch', const Color(0xFFB0558F), () => newNote(context, NoteType.sketch)),
      (Icons.article_rounded, 'Doc', const Color(0xFF3A7FA0), () => push(context, DocEditor(doc: store.createDoc()))),
      (
        Icons.grid_on_rounded,
        'Sheet',
        const Color(0xFF2F6F6A),
        () => push(context, SheetEditor(sheet: store.createSheet())),
      ),
    ];

    final modules = <(IconData, String, String, Color, VoidCallback)>[
      (
        Icons.sticky_note_2_rounded,
        'Notes',
        '${notes.where((n) => n.type == NoteType.text).length} pages',
        Qalam.ink,
        () => onOpenTab(1),
      ),
      (
        Icons.checklist_rtl_rounded,
        'Checklists',
        '${notes.where((n) => n.type == NoteType.checklist).length} lists',
        Qalam.leaf,
        () => push(context, const NotesScreen(fixedType: NoteType.checklist)),
      ),
      (
        Icons.graphic_eq_rounded,
        'Voice',
        '${notes.where((n) => n.type == NoteType.voice).length} memos',
        Qalam.clay,
        () => push(context, const NotesScreen(fixedType: NoteType.voice)),
      ),
      (
        Icons.gesture_rounded,
        'Sketches',
        '${notes.where((n) => n.type == NoteType.sketch).length} drawings',
        const Color(0xFFB0558F),
        () => push(context, const NotesScreen(fixedType: NoteType.sketch)),
      ),
      (Icons.article_rounded, 'Documents', '${store.docs.length} docs', const Color(0xFF3A7FA0), () => onOpenTab(2)),
      (
        Icons.table_chart_rounded,
        'Sheets',
        '${store.sheets.length} sheets',
        const Color(0xFF2F6F6A),
        () => push(context, const SheetsScreen()),
      ),
      (
        Icons.receipt_long_rounded,
        'Expenses',
        money(spent, s.currency),
        Qalam.saffron,
        () => push(context, const ExpensesScreen()),
      ),
      (
        Icons.menu_book_rounded,
        'Khata',
        '${store.parties.length} parties',
        const Color(0xFF5B5BA8),
        () => push(context, const KhataScreen()),
      ),
      (
        Icons.track_changes_rounded,
        'Habits',
        '${store.habits.length} goals',
        const Color(0xFF7A9A3C),
        () => push(context, const HabitsScreen()),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // ---------- Header ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat('EEEE · d MMMM').format(DateTime.now()).toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.w800,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkTitle('${_greeting()}${s.userName.isEmpty ? '' : ',\n${s.userName}'}', size: 32),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Today & calendar',
                      onPressed: () => push(context, const TodayScreen()),
                      icon: const Icon(Icons.calendar_month_rounded),
                    ),
                    IconButton(
                      tooltip: 'Settings',
                      onPressed: () => push(context, const SettingsScreen()),
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Material(
                  color: Qalam.card(context),
                  shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => push(context, const SearchScreen()),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      child: Row(
                        children: [
                          const Icon(Icons.search_rounded, color: Qalam.saffron),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Find anything you wrote…',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // ---------- Quick create ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
                child: Row(
                  children: [
                    for (final q in quick)
                      Expanded(
                        child: InkResponse(
                          onTap: () => AdService.then(AdSlot.quickCreate, q.$4),
                          radius: 34,
                          child: Column(
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: q.$3.withValues(alpha: Qalam.dark(context) ? 0.3 : 0.12),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: q.$3.withValues(alpha: 0.25)),
                                ),
                                child: Icon(q.$1, color: Qalam.dark(context) ? Colors.white : q.$3),
                              ),
                              const SizedBox(height: 6),
                              Text(q.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // ---------- Money ledger card ----------
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: _LedgerCard(
                  income: income,
                  spent: spent,
                  budget: s.monthlyBudget,
                  currency: s.currency,
                  toGet: store.totalToReceive,
                  toGive: store.totalToPay,
                  hasKhata: store.parties.isNotEmpty,
                  onTap: () => onOpenTab(3),
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: AdBanner(AdSlot.bannerHome)),
              ),
            ),
            const SliverToBoxAdapter(child: SectionTitle('Your desk')),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 11),
              sliver: SliverGrid.count(
                crossAxisCount: 3,
                childAspectRatio: 0.98,
                children: [
                  for (final m in modules)
                    PaperCard(
                      spine: m.$4,
                      padding: const EdgeInsets.fromLTRB(10, 12, 8, 10),
                      onTap: () => AdService.then(switch (m.$2) {
                        'Expenses' => AdSlot.expense,
                        'Khata' => AdSlot.khata,
                        _ => AdSlot.desk,
                      }, m.$5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(m.$1, color: Qalam.dark(context) ? Colors.white70 : m.$4, size: 24),
                          const Spacer(),
                          Text(
                            m.$2,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            m.$3,
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (store.habits.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: SectionTitle(
                  "Today's habits",
                  trailing: TextButton(onPressed: () => push(context, const HabitsScreen()), child: const Text('All')),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    children: [
                      for (final h in store.habits)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: h.isDone(DateTime.now()),
                            showCheckmark: true,
                            label: Text('${h.name} · ${h.streak()}d'),
                            onSelected: (_) => store.toggleHabit(h, DateTime.now()),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
            if (upcoming.isNotEmpty) ...[
              const SliverToBoxAdapter(child: SectionTitle('Coming up')),
              SliverList.list(
                children: [
                  for (final n in upcoming.take(3))
                    PaperCard(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      onTap: () => openNote(context, n),
                      child: Row(
                        children: [
                          const Icon(Icons.alarm_rounded, color: Qalam.saffron),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              n.title.isEmpty ? 'Untitled' : n.title,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(dateTime(n.reminder!), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            SliverToBoxAdapter(
              child: SectionTitle(
                'Recently written',
                trailing: TextButton(onPressed: () => onOpenTab(1), child: const Text('See all')),
              ),
            ),
            if (recent.isEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: EmptyState(
                    icon: Icons.edit_note_rounded,
                    title: 'A clean page',
                    subtitle: 'Tap the saffron + to write your first note.',
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                sliver: SliverList.list(
                  children: [for (final n in recent) NoteCard(note: n, onTap: () => openNote(context, n))],
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }
}

/// Ink-blue "ledger page" with ruled lines and a saffron margin.
class _LedgerCard extends StatelessWidget {
  const _LedgerCard({
    required this.income,
    required this.spent,
    required this.budget,
    required this.currency,
    required this.toGet,
    required this.toGive,
    required this.hasKhata,
    required this.onTap,
  });
  final double income, spent, budget, toGet, toGive;
  final String currency;
  final bool hasKhata;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const fg = Colors.white;
    final dim = Colors.white.withValues(alpha: 0.7);
    return Material(
      color: Qalam.ink,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: CustomPaint(
          painter: _LedgerLines(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(30, 18, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'LEDGER · ${monthLabel(DateTime.now()).toUpperCase()}',
                      style: TextStyle(color: dim, fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w800),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_outward_rounded, color: dim, size: 18),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  money(income - spent, currency),
                  style: const TextStyle(fontFamily: Qalam.serif, color: fg, fontSize: 34),
                ),
                Text('left this month', style: TextStyle(color: dim, fontSize: 12)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _figure('Came in', money(income, currency), const Color(0xFF8FD6A8))),
                    Expanded(child: _figure('Went out', money(spent, currency), const Color(0xFFF5A58F))),
                  ],
                ),
                if (budget > 0) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: (spent / budget).clamp(0, 1).toDouble(),
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: 0.15),
                      color: spent > budget ? const Color(0xFFF5A58F) : Qalam.saffron,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${(spent / budget * 100).toStringAsFixed(0)}% of ${money(budget, currency)} budget',
                    style: TextStyle(color: dim, fontSize: 11.5),
                  ),
                ],
                if (hasKhata) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Khata  ·  to get ${money(toGet, currency)}  ·  to give ${money(toGive, currency)}',
                    style: TextStyle(color: dim, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _figure(String label, String value, Color color) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 11)),
      Text(
        value,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ],
  );
}

class _LedgerLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..strokeWidth = 1;
    for (var y = 26.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    canvas.drawLine(
      const Offset(18, 0),
      Offset(18, size.height),
      Paint()
        ..color = Qalam.saffron.withValues(alpha: 0.7)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

IconData noteTypeIcon(NoteType t) => switch (t) {
  NoteType.checklist => Icons.checklist_rounded,
  NoteType.voice => Icons.mic_rounded,
  NoteType.sketch => Icons.gesture_rounded,
  _ => Icons.notes_rounded,
};
