import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/ad_service.dart';
import '../services/export_service.dart';
import '../services/media_service.dart';
import '../services/pdf_service.dart';
import '../services/speech_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../utils/voice_parse.dart';
import '../widgets/brand.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

IconData categoryIcon(String c) => switch (c) {
  'Food' => Icons.restaurant,
  'Groceries' => Icons.local_grocery_store,
  'Transport' => Icons.directions_car,
  'Shopping' => Icons.shopping_bag,
  'Bills' => Icons.receipt,
  'Rent' => Icons.home,
  'Health' => Icons.local_hospital,
  'Education' => Icons.school,
  'Entertainment' => Icons.movie,
  'Mobile & Internet' => Icons.wifi,
  'Fuel' => Icons.local_gas_station,
  'Family' => Icons.family_restroom,
  'Charity' => Icons.volunteer_activism,
  'Salary' => Icons.work,
  'Business' => Icons.storefront,
  'Freelance' => Icons.laptop_mac,
  'Gift' => Icons.card_giftcard,
  'Refund' => Icons.replay,
  _ => Icons.category,
};

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Expenses')),
    body: const ExpensesBody(),
    bottomNavigationBar: const AdBanner(AdSlot.bannerMoney),
  );
}

class ExpensesBody extends StatefulWidget {
  const ExpensesBody({super.key});

  @override
  State<ExpensesBody> createState() => _ExpensesBodyState();
}

class _ExpensesBodyState extends State<ExpensesBody> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shiftMonth(int d) => setState(() => _month = DateTime(_month.year, _month.month + d));

  Future<void> _budget(AppStore store) async {
    final v = await promptText(
      context,
      'Monthly budget',
      initial: store.settings.monthlyBudget == 0 ? '' : store.settings.monthlyBudget.toStringAsFixed(0),
      keyboard: TextInputType.number,
    );
    if (v == null) return;
    store.settings.monthlyBudget = double.tryParse(v) ?? 0;
    store.changed();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.settings.currency;
    final list = store.expensesInMonth(_month);
    final income = store.totalIncome(list), spent = store.totalSpent(list);
    final byCat = store.spendByCategory(list);
    final budget = store.settings.monthlyBudget;

    final months = List.generate(6, (i) => DateTime(_month.year, _month.month - 5 + i));
    final monthSpend = months.map((m) => store.totalSpent(store.expensesInMonth(m))).toList();

    final grouped = <String, List<Expense>>{};
    for (final e in list) {
      grouped.putIfAbsent(shortDate(e.date), () => []).add(e);
    }

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
        children: [
          Row(
            children: [
              IconButton(onPressed: () => _shiftMonth(-1), icon: const Icon(Icons.chevron_left)),
              Expanded(
                child: Text(
                  monthLabel(_month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(onPressed: () => _shiftMonth(1), icon: const Icon(Icons.chevron_right)),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (v) async {
                  final period = monthLabel(_month);
                  try {
                    switch (v) {
                      case 'sms':
                        await addFromSms(context);
                      case 'budget':
                        await _budget(store);
                      case 'xlsx':
                        await ExportService.expensesToExcel(list, period);
                      case 'xlsxAll':
                        await ExportService.expensesToExcel(store.expenses, 'all');
                      case 'pdf':
                        await PdfService.sharePdf(
                          await PdfService.expenses(list, period, cur, byCat),
                          'Expenses $period',
                        );
                      case 'print':
                        await PdfService.printPdf(
                          await PdfService.expenses(list, period, cur, byCat),
                          'Expenses $period',
                        );
                    }
                  } catch (e) {
                    if (context.mounted) toast(context, 'Could not export: $e');
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'sms', child: Text('Add from bank / wallet SMS')),
                  PopupMenuItem(value: 'budget', child: Text('Set monthly budget')),
                  PopupMenuItem(value: 'xlsx', child: Text('Export month to Excel')),
                  PopupMenuItem(value: 'xlsxAll', child: Text('Export all to Excel')),
                  PopupMenuItem(value: 'pdf', child: Text('PDF report')),
                  PopupMenuItem(value: 'print', child: Text('Print report')),
                ],
              ),
            ],
          ),
          Row(
            children: [
              _stat(context, 'Income', money(income, cur), Qalam.leaf),
              _stat(context, 'Spent', money(spent, cur), cs.error),
              _stat(context, 'Balance', money(income - spent, cur), cs.primary),
            ],
          ),
          if (budget > 0)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Budget', style: TextStyle(fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Text('${money(spent, cur)} of ${money(budget, cur)}'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (spent / budget).clamp(0, 1).toDouble(),
                      minHeight: 10,
                      borderRadius: BorderRadius.circular(6),
                      color: spent > budget ? cs.error : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      spent > budget
                          ? 'Over budget by ${money(spent - budget, cur)}'
                          : '${money(budget - spent, cur)} left this month',
                      style: TextStyle(color: spent > budget ? cs.error : cs.onSurfaceVariant, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            TextButton.icon(
              onPressed: () => _budget(store),
              icon: const Icon(Icons.savings_outlined),
              label: const Text('Set a monthly budget'),
            ),
          if (byCat.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 130,
                      child: DonutChart(
                        values: byCat.values.toList(),
                        center: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Spent', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                            Text(
                              NumberFormat.compact().format(spent),
                              style: const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: [
                          for (final (i, e) in byCat.entries.take(6).indexed)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: chartPalette[i % chartPalette.length],
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      e.key,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  Text(
                                    '${(e.value / spent * 100).toStringAsFixed(0)}%',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (store.expenses.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Wallets (all time)', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final w in store.balanceByMethod().entries)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(w.key, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                                Text(
                                  money(w.value, cur, sign: true),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: w.value >= 0 ? Qalam.leaf : cs.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    if (store.expenses.any((e) => e.repeats)) ...[
                      const SizedBox(height: 12),
                      const Text('Repeating', style: TextStyle(fontWeight: FontWeight.w700)),
                      for (final r in store.expenses.where((e) => e.repeats))
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(categoryIcon(r.category), size: 20),
                          title: Text('${r.category} · ${money(r.amount, cur)} ${r.repeat}'),
                          subtitle: Text(r.nextDue == null ? '' : 'Next: ${shortDate(r.nextDue!)}'),
                          trailing: TextButton(
                            onPressed: () {
                              r.repeat = 'none';
                              r.nextDue = null;
                              store.changed();
                            },
                            child: const Text('Stop'),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Last 6 months', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  BarChart(values: monthSpend, labels: months.map((m) => DateFormat('MMM').format(m)).toList()),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                icon: Icons.receipt_long,
                title: 'No transactions this month',
                subtitle: 'Tap + to add an expense or income.',
              ),
            ),
          for (final g in grouped.entries) ...[
            SectionTitle(
              g.key,
              trailing: Text(
                money(g.value.fold(0.0, (s, e) => s + e.signed), cur, sign: true),
                style: TextStyle(color: cs.onSurfaceVariant),
              ),
            ),
            for (final e in g.value)
              Dismissible(
                key: ValueKey(e.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: cs.errorContainer,
                  child: const Icon(Icons.delete),
                ),
                onDismissed: (_) {
                  store.deleteExpense(e);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('Deleted'),
                      action: SnackBarAction(label: 'Undo', onPressed: () => store.addExpense(e)),
                    ),
                  );
                },
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: (e.isIncome ? Qalam.leaf : cs.error).withValues(alpha: 0.12),
                    child: Icon(categoryIcon(e.category), color: e.isIncome ? Qalam.leaf : cs.error),
                  ),
                  title: Text(e.category),
                  subtitle: Text(
                    [
                      if (e.note.isNotEmpty) e.note,
                      e.method,
                      if (e.repeats) '↻ ${e.repeat}',
                      if (e.photo != null) '📎 receipt',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Text(
                    money(e.signed, cur, sign: true),
                    style: TextStyle(fontWeight: FontWeight.w700, color: e.isIncome ? Qalam.leaf : cs.error),
                  ),
                  onTap: () => showExpenseForm(context, existing: e),
                ),
              ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showExpenseForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color color) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            FittedBox(
              child: Text(
                value,
                style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Paste a bank / JazzCash / Easypaisa SMS and turn it into an entry.
Future<void> addFromSms(BuildContext context, [String? text]) async {
  final t =
      text ?? await promptText(context, 'Paste bank or wallet SMS', hint: 'e.g. Rs 1,250 debited at KFC…', maxLines: 5);
  if (t == null || t.trim().isEmpty || !context.mounted) return;
  final r = parseTransactionSms(t);
  if (r == null) {
    toast(context, "Couldn't find an amount in that message");
    return;
  }
  final guess = parseVoiceMoney(r.merchant);
  await showExpenseForm(
    context,
    draft: Expense(
      id: '',
      amount: r.amount,
      isIncome: r.isIncome,
      method: r.method,
      note: r.merchant,
      category: guess.category ?? (r.isIncome ? 'Other' : 'Shopping'),
    ),
  );
}

Future<void> showExpenseForm(BuildContext context, {Expense? existing, Expense? draft}) {
  final store = context.read<AppStore>();
  final src = existing ?? draft;
  final amount = TextEditingController(
    text: src == null ? '' : src.amount.toStringAsFixed(src.amount % 1 == 0 ? 0 : 2),
  );
  final note = TextEditingController(text: src?.note ?? '');
  var isIncome = src?.isIncome ?? false;
  var category = src?.category ?? 'Food';
  var method = src?.method ?? 'Cash';
  var date = existing?.date ?? DateTime.now();
  var repeat = existing?.repeat ?? 'none';
  String? photo = existing?.photo;
  var listening = false;
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final cats = isIncome ? incomeCategories : expenseCategories;
        if (!cats.contains(category)) category = cats.first;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Expense'), icon: Icon(Icons.north_east)),
                    ButtonSegment(value: true, label: Text('Income'), icon: Icon(Icons.south_west)),
                  ],
                  selected: {isIncome},
                  onSelectionChanged: (s) => set(() => isIncome = s.first),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: Icon(listening ? Icons.graphic_eq : Icons.mic_none_rounded),
                  label: Text(
                    listening ? 'Listening… say e.g. "petrol 2000"' : 'Speak it: "lunch 650" or "salary 85 hazar"',
                  ),
                  onPressed: () async {
                    if (listening) {
                      await SpeechService.stop();
                      set(() => listening = false);
                      return;
                    }
                    final ok = await SpeechService.listen((text, isFinal) {
                      final r = parseVoiceMoney(text);
                      set(() {
                        if (r.amount != null) amount.text = r.amount!.toStringAsFixed(r.amount! % 1 == 0 ? 0 : 2);
                        if (r.isIncome == true) isIncome = true;
                        if (r.category != null) category = r.category!;
                        if (r.note.isNotEmpty) note.text = r.note;
                        if (isFinal) listening = false;
                      });
                    });
                    if (!ok && ctx.mounted) toast(ctx, 'Speech recognition is not available');
                    set(() => listening = ok);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amount,
                  autofocus: existing == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  decoration: InputDecoration(labelText: 'Amount', prefixText: '${store.settings.currency} '),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final c in cats)
                      ChoiceChip(
                        avatar: Icon(categoryIcon(c), size: 16),
                        label: Text(c),
                        selected: category == c,
                        onSelected: (_) => set(() => category = c),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(labelText: 'Note (optional)'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in paymentMethods)
                      ChoiceChip(label: Text(m), selected: method == m, onSelected: (_) => set(() => method = m)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.repeat_rounded, size: 20),
                    const SizedBox(width: 12),
                    const Text('Repeat'),
                    const Spacer(),
                    DropdownButton<String>(
                      value: repeat,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(value: 'none', child: Text('Never')),
                        DropdownMenuItem(value: 'daily', child: Text('Every day')),
                        DropdownMenuItem(value: 'weekly', child: Text('Every week')),
                        DropdownMenuItem(value: 'monthly', child: Text('Every month')),
                        DropdownMenuItem(value: 'yearly', child: Text('Every year')),
                      ],
                      onChanged: (v) => set(() => repeat = v ?? 'none'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    if (photo != null && File(photo!).existsSync())
                      GestureDetector(
                        onTap: () => showDialog(
                          context: ctx,
                          builder: (_) => Dialog(child: InteractiveViewer(child: Image.file(File(photo!)))),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(File(photo!), width: 56, height: 56, fit: BoxFit.cover),
                        ),
                      ),
                    if (photo != null)
                      IconButton(onPressed: () => set(() => photo = null), icon: const Icon(Icons.close)),
                    TextButton.icon(
                      onPressed: () async {
                        final p = await MediaService.pickImage(camera: true);
                        if (p != null) set(() => photo = p);
                      },
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(photo == null ? 'Receipt photo' : 'Retake'),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final p = await MediaService.pickImage(camera: false);
                        if (p != null) set(() => photo = p);
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery'),
                    ),
                  ],
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today),
                  title: Text(shortDate(date)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) set(() => date = DateTime(d.year, d.month, d.day, date.hour, date.minute));
                  },
                ),
                Row(
                  children: [
                    if (existing != null)
                      TextButton.icon(
                        onPressed: () {
                          store.deleteExpense(existing);
                          Navigator.pop(ctx);
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete'),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        final v = double.tryParse(amount.text) ?? 0;
                        if (v <= 0) return;
                        if (existing != null) {
                          existing
                            ..amount = v
                            ..isIncome = isIncome
                            ..category = category
                            ..note = note.text.trim()
                            ..method = method
                            ..date = date
                            ..photo = photo;
                          if (existing.repeat != repeat) {
                            existing
                              ..repeat = repeat
                              ..nextDue = repeat == 'none' ? null : existing.advance(date);
                          }
                          store.updateExpense();
                        } else {
                          store.addExpense(
                            Expense(
                              id: newId(),
                              amount: v,
                              isIncome: isIncome,
                              category: category,
                              note: note.text.trim(),
                              method: method,
                              date: date,
                              photo: photo,
                              repeat: repeat,
                            )..nextDue = null,
                          );
                          store.postRecurring();
                        }
                        SpeechService.stop();
                        Navigator.pop(ctx);
                        AdService.interstitial(AdSlot.save);
                      },
                      child: const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
