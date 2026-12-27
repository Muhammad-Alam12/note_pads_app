import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../services/share_intent_service.dart';
import '../utils/voice_parse.dart';
import '../widgets/brand.dart';
import 'dashboard_screen.dart';
import 'docs_screen.dart';
import 'expenses_screen.dart';
import 'habits_screen.dart';
import 'khata_screen.dart';
import 'money_screen.dart';
import 'nav.dart';
import 'notes_screen.dart';
import 'sheet_editor.dart';
import 'today_screen.dart';
import '../services/ad_service.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int index = 0;

  @override
  void initState() {
    super.initState();
    ShareIntentService.listen(_onShared, onAction: _onAction);
    ShareIntentService.initial().then((t) {
      if (t != null && t.trim().isNotEmpty) _onShared(t);
    });
    ShareIntentService.initialAction().then((a) {
      if (a != null) WidgetsBinding.instance.addPostFrameCallback((_) => _onAction(a));
    });
  }

  /// Home-screen widget buttons.
  void _onAction(String a) {
    if (!mounted) return;
    switch (a) {
      case 'note':
        newNote(context, NoteType.text);
      case 'list':
        newNote(context, NoteType.checklist);
      case 'voice':
        newNote(context, NoteType.voice);
      case 'expense':
        showExpenseForm(context);
    }
  }

  /// Text shared from another app becomes a new note.
  Future<void> _onShared(String text) async {
    if (!mounted) return;
    final store = context.read<AppStore>();
    if (parseTransactionSms(text) != null) {
      final asExpense = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Looks like a payment'),
          content: const Text('Save it as an expense / income entry, or as a note?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Note')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Expense')),
          ],
        ),
      );
      if (asExpense == null || !mounted) return;
      if (asExpense) return addFromSms(context, text);
    }
    final lines = text.trim().split('\n');
    final first = lines.first.trim();
    final title = lines.length > 1 && first.length <= 80 ? first : '';
    final body = title.isEmpty ? text.trim() : lines.skip(1).join('\n').trim();
    final n = store.createNote(title: title, body: body);
    openNote(context, n);
  }

  Future<void> go(int i) async {
    if (i != index) await AdService.interstitial(AdSlot.bottomNav);
    if (mounted) setState(() => index = i);
  }

  void _create() {
    final store = context.read<AppStore>();
    final items = <(IconData, String, Color, VoidCallback)>[
      (Icons.edit_note_rounded, 'Note', Qalam.ink, () => newNote(context, NoteType.text)),
      (Icons.checklist_rounded, 'Checklist', Qalam.leaf, () => newNote(context, NoteType.checklist)),
      (Icons.mic_rounded, 'Voice', Qalam.clay, () => newNote(context, NoteType.voice)),
      (Icons.gesture_rounded, 'Sketch', const Color(0xFFB0558F), () => newNote(context, NoteType.sketch)),
      (Icons.article_rounded, 'Document', const Color(0xFF3A7FA0), () => showTemplatePicker(context)),
      (
        Icons.grid_on_rounded,
        'Sheet',
        const Color(0xFF2F6F6A),
        () => push(context, SheetEditor(sheet: store.createSheet())),
      ),
      (Icons.receipt_long_rounded, 'Expense', Qalam.saffron, () => showExpenseForm(context)),
      (Icons.menu_book_rounded, 'Khata', const Color(0xFF5B5BA8), () => push(context, const KhataScreen())),
      (Icons.document_scanner_rounded, 'Scan + OCR', const Color(0xFF8E8064), () => scanToNote(context)),
      (Icons.calendar_month_rounded, 'Today', const Color(0xFFD97A3A), () => push(context, const TodayScreen())),
      (Icons.track_changes_rounded, 'Habit', const Color(0xFF7A9A3C), () => push(context, const HabitsScreen())),
    ];
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const InkTitle('Create', size: 26),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.82,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final it in items)
                    PaperCard(
                      margin: EdgeInsets.zero,
                      padding: const EdgeInsets.all(6),
                      onTap: () {
                        Navigator.pop(ctx);
                        AdService.then(switch (it.$2) {
                          'Expense' => AdSlot.expense,
                          'Khata' => AdSlot.khata,
                          _ => AdSlot.quickCreate,
                        }, it.$4);
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Qalam.readable(
                                context,
                                it.$3,
                              ).withValues(alpha: Qalam.dark(context) ? 0.22 : 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(it.$1, color: Qalam.readable(context, it.$3), size: 26),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            it.$2,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [DashboardScreen(onOpenTab: go), const NotesScreen(), const DocsScreen(), const MoneyScreen()];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: QalamNavBar(
        index: index,
        onTap: go,
        onCreate: _create,
        items: const [
          (Icons.home_outlined, Icons.home_rounded, 'Home'),
          (Icons.sticky_note_2_outlined, Icons.sticky_note_2_rounded, 'Notes'),
          (Icons.description_outlined, Icons.description_rounded, 'Docs'),
          (Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Money'),
        ],
      ),
    );
  }
}
