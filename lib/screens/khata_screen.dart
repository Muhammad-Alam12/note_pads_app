import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/ad_service.dart';
import '../services/export_service.dart';
import '../services/pdf_service.dart';
import '../services/media_service.dart';
import '../services/reminder_service.dart';
import '../services/speech_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../utils/voice_parse.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import 'nav.dart';

class KhataScreen extends StatelessWidget {
  const KhataScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Khata book')),
    body: const KhataBody(),
    bottomNavigationBar: const AdBanner(AdSlot.bannerMoney),
  );
}

class KhataBody extends StatefulWidget {
  const KhataBody({super.key});

  @override
  State<KhataBody> createState() => _KhataBodyState();
}

class _KhataBodyState extends State<KhataBody> {
  String _q = '';
  bool _suppliers = false;

  Future<void> _addParty() async {
    final name = TextEditingController(), phone = TextEditingController();
    var supplier = _suppliers;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Add party'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Customer')),
                  ButtonSegment(value: true, label: Text('Supplier')),
                ],
                selected: {supplier},
                onSelectionChanged: (s) => set(() => supplier = s.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Name'),
                textCapitalization: TextCapitalization.words,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: phone,
                decoration: const InputDecoration(labelText: 'Phone (optional)'),
                keyboardType: TextInputType.phone,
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
    if (ok != true || name.text.trim().isEmpty || !mounted) return;
    final p = context.read<AppStore>().addParty(name.text, phone: phone.text, supplier: supplier);
    await push(context, PartyScreen(party: p));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.settings.currency;
    final parties =
        store.parties
            .where((p) => p.isSupplier == _suppliers)
            .where((p) => _q.isEmpty || p.name.toLowerCase().contains(_q) || p.phone.contains(_q))
            .toList()
          ..sort((a, b) => store.balanceFor(b.id).abs().compareTo(store.balanceFor(a.id).abs()));
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('You will get', style: TextStyle(color: cs.onSurfaceVariant)),
                        Text(
                          money(store.totalToReceive, cur),
                          style: const TextStyle(color: Qalam.leaf, fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  Container(width: 1, height: 40, color: cs.outlineVariant),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('You will give', style: TextStyle(color: cs.onSurfaceVariant)),
                        Text(
                          money(store.totalToPay, cur),
                          style: TextStyle(color: cs.error, fontSize: 20, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text('Customers (${store.parties.where((p) => !p.isSupplier).length})'),
              ),
              ButtonSegment(value: true, label: Text('Suppliers (${store.parties.where((p) => p.isSupplier).length})')),
            ],
            selected: {_suppliers},
            onSelectionChanged: (s) => setState(() => _suppliers = s.first),
          ),
          const SizedBox(height: 8),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name or phone',
              isDense: true,
            ),
            onChanged: (v) => setState(() => _q = v.toLowerCase()),
          ),
          const SizedBox(height: 8),
          if (parties.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: EmptyState(
                icon: Icons.menu_book,
                title: 'Your digital khata',
                subtitle: 'Add customers and suppliers, record "You gave" and "You got", and share statements.',
              ),
            ),
          for (final p in parties)
            Builder(
              builder: (_) {
                final bal = store.balanceFor(p.id);
                final last = store.entriesFor(p.id);
                return PaperCard(
                  spine: bal > 0
                      ? Qalam.leaf
                      : bal < 0
                      ? Qalam.clay
                      : Qalam.rule,
                  padding: EdgeInsets.zero,
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase())),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Builder(
                      builder: (_) {
                        final d = p.dueDate;
                        if (d != null && bal != 0) {
                          final late = DateTime.now().difference(DateTime(d.year, d.month, d.day)).inDays;
                          return Text(
                            late > 0 ? 'Overdue $late d · due ${shortDate(d)}' : 'Due ${shortDate(d)}',
                            style: TextStyle(color: late >= 0 ? cs.error : null, fontWeight: FontWeight.w600),
                          );
                        }
                        return Text(last.isEmpty ? 'No entries yet' : relative(last.first.date));
                      },
                    ),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          money(bal.abs(), cur),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: bal > 0
                                ? Qalam.leaf
                                : bal < 0
                                ? cs.error
                                : null,
                          ),
                        ),
                        Text(
                          bal > 0
                              ? 'You\'ll get'
                              : bal < 0
                              ? 'You\'ll give'
                              : 'Settled',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                    onTap: () => push(context, PartyScreen(party: p)),
                  ),
                );
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: _addParty,
        icon: const Icon(Icons.person_add),
        label: Text(_suppliers ? 'Add supplier' : 'Add customer'),
      ),
    );
  }
}

class PartyScreen extends StatelessWidget {
  const PartyScreen({super.key, required this.party});
  final KhataParty party;

  Future<void> _entry(BuildContext context, bool gave, {KhataEntry? existing}) async {
    final store = context.read<AppStore>();
    final amount = TextEditingController(text: existing?.amount.toString() ?? '');
    final note = TextEditingController(text: existing?.note ?? '');
    var date = existing?.date ?? DateTime.now();
    String? photo = existing?.photo;
    var listening = false;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                gave ? 'You gave to ${party.name}' : 'You got from ${party.name}',
                style: Theme.of(ctx).textTheme.titleMedium
                    ?.copyWith(color: gave ? Theme.of(ctx).colorScheme.error : Qalam.leaf),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: Icon(listening ? Icons.graphic_eq : Icons.mic_none_rounded),
                label: Text(listening ? 'Listening…' : 'Speak: "500 chini aur atta"'),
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
              const SizedBox(height: 10),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Details (items, bill no.)'),
              ),
              Row(
                children: [
                  if (photo != null && File(photo!).existsSync())
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(photo!), width: 48, height: 48, fit: BoxFit.cover),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      final p = await MediaService.pickImage(camera: true);
                      if (p != null) set(() => photo = p);
                    },
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: Text(photo == null ? 'Bill photo' : 'Retake'),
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
                  if (d != null) set(() => date = d);
                },
              ),
              Row(
                children: [
                  if (existing != null)
                    TextButton.icon(
                      onPressed: () {
                        store.deleteKhataEntry(existing);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: gave ? Theme.of(ctx).colorScheme.error : Qalam.leaf),
                    onPressed: () {
                      final v = double.tryParse(amount.text) ?? 0;
                      if (v <= 0) return;
                      if (existing != null) {
                        existing
                          ..amount = v
                          ..note = note.text.trim()
                          ..date = date
                          ..photo = photo;
                        store.changed();
                      } else {
                        store.addKhataEntry(
                          KhataEntry(
                            id: newId(),
                            partyId: party.id,
                            amount: v,
                            gave: gave,
                            note: note.text.trim(),
                            date: date,
                            photo: photo,
                          ),
                        );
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
      ),
    );
  }

  /// "Previous balance + this bill = total payable" message for one entry.
  String _bill(KhataEntry e, double runningAfter, String cur) {
    final before = runningAfter - e.signed;
    String side(double v) => v >= 0 ? money(v, cur) : '- ${money(-v, cur)}';
    return [
      '*${party.name}* · ${shortDate(e.date)}',
      if (e.note.isNotEmpty) e.note,
      '',
      'Previous balance: ${side(before)}',
      '${e.gave ? 'This bill' : 'Payment received'}: ${e.gave ? '+' : '-'} ${money(e.amount, cur)}',
      '———',
      runningAfter >= 0
          ? 'Total payable: ${money(runningAfter, cur)}'
          : 'Advance with us: ${money(-runningAfter, cur)}',
      if (party.dueDate != null && runningAfter > 0) 'Due by ${shortDate(party.dueDate!)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cs = Theme.of(context).colorScheme;
    final cur = store.settings.currency;
    final entries = store.entriesFor(party.id);
    final bal = store.balanceFor(party.id);
    // Running balance, oldest first.
    final running = <String, double>{};
    var acc = 0.0;
    for (final e in entries.reversed) {
      acc += e.signed;
      running[e.id] = acc;
    }
    final due = party.dueDate;
    final overdueDays = due == null ? 0 : DateTime.now().difference(DateTime(due.year, due.month, due.day)).inDays;
    final reminder = bal > 0
        ? 'Assalam-o-Alaikum ${party.name}, a friendly reminder that ${money(bal, cur)} is due${due == null ? ' as of ${shortDate(DateTime.now())}' : ' on ${shortDate(due)}'}. Thank you!'
        : 'Hi ${party.name}, your account balance is ${money(bal.abs(), cur)} as of ${shortDate(DateTime.now())}.';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(party.name),
            if (party.phone.isNotEmpty)
              Text(
                party.phone,
                style: TextStyle(fontFamily: Qalam.sans, fontSize: 12, color: cs.onSurfaceVariant),
              ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Statement',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => showExportSheet(context, 'Statement', [
              ExportOption(
                Icons.picture_as_pdf,
                'Share PDF statement',
                () async =>
                    PdfService.sharePdf(await PdfService.khataStatement(party, entries, cur), 'Khata ${party.name}'),
              ),
              ExportOption(
                Icons.print,
                'Print statement',
                () async =>
                    PdfService.printPdf(await PdfService.khataStatement(party, entries, cur), 'Khata ${party.name}'),
              ),
              ExportOption(Icons.table_view, 'Export to Excel', () => ExportService.khataToExcel(party, entries)),
            ]),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') {
                final n = await promptText(context, 'Name', initial: party.name);
                if (n != null && n.trim().isNotEmpty) party.name = n.trim();
                if (!context.mounted) return;
                final ph = await promptText(context, 'Phone', initial: party.phone, keyboard: TextInputType.phone);
                if (ph != null) party.phone = ph.trim();
                store.changed();
              } else if (v == 'due') {
                final d = await showDatePicker(
                  context: context,
                  initialDate: party.dueDate ?? DateTime.now().add(const Duration(days: 7)),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  helpText: 'Payment due on',
                );
                if (d == null) return;
                party.dueDate = d;
                store.changed();
                final at = DateTime(d.year, d.month, d.day, 10);
                if (at.isAfter(DateTime.now())) {
                  await ReminderService.schedule(
                    'due_${party.id}',
                    'Khata payment due: ${party.name}',
                    '${money(store.balanceFor(party.id).abs(), cur)} is due today',
                    at,
                  );
                }
                if (context.mounted) toast(context, 'Due date set. You\'ll get a reminder at 10 AM that day');
              } else if (v == 'cleardue') {
                party.dueDate = null;
                ReminderService.cancel('due_${party.id}');
                store.changed();
              } else if (v == 'delete') {
                if (await confirm(context, 'Delete ${party.name}?', 'All of their entries will be deleted.')) {
                  store.deleteParty(party);
                  if (context.mounted) Navigator.pop(context);
                }
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'due', child: Text(party.dueDate == null ? 'Set due date' : 'Change due date')),
              if (party.dueDate != null) const PopupMenuItem(value: 'cleardue', child: Text('Clear due date')),
              const PopupMenuItem(value: 'edit', child: Text('Edit details')),
              const PopupMenuItem(value: 'delete', child: Text('Delete party')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bal > 0
                              ? 'You will get'
                              : bal < 0
                              ? 'You will give'
                              : 'Settled up',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                        if (due != null && bal != 0)
                          Text(
                            overdueDays > 0
                                ? 'Overdue by $overdueDays day${overdueDays == 1 ? '' : 's'}'
                                : overdueDays == 0
                                ? 'Due today'
                                : 'Due ${shortDate(due)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: overdueDays >= 0 ? cs.error : cs.onSurfaceVariant,
                            ),
                          ),
                        Text(
                          money(bal.abs(), cur),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: bal > 0
                                ? Qalam.leaf
                                : bal < 0
                                ? cs.error
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => ExportService.shareText(reminder),
                    icon: const Icon(Icons.send),
                    label: const Text('Remind'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text('ENTRIES', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ),
                SizedBox(
                  width: 80,
                  child: Text(
                    'YOU GAVE',
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, color: cs.error),
                  ),
                ),
                const SizedBox(
                  width: 80,
                  child: Text(
                    'YOU GOT',
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12, color: Qalam.leaf),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: entries.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long,
                    title: 'No entries yet',
                    subtitle: 'Use the buttons below to record money. Long-press an entry to share it as a bill.',
                  )
                : ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final e = entries[i];
                      final r = running[e.id] ?? 0;
                      return InkWell(
                        onTap: () => _entry(context, e.gave, existing: e),
                        onLongPress: () => ExportService.shareText(_bill(e, r, cur)),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(shortDate(e.date), style: const TextStyle(fontWeight: FontWeight.w600)),
                                    if (e.note.isNotEmpty)
                                      Text(e.note, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                                    if (e.photo != null && File(e.photo!).existsSync())
                                      GestureDetector(
                                        onTap: () => showDialog(
                                          context: context,
                                          builder: (_) =>
                                              Dialog(child: InteractiveViewer(child: Image.file(File(e.photo!)))),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(vertical: 4),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(6),
                                            child: Image.file(File(e.photo!), height: 44, width: 64, fit: BoxFit.cover),
                                          ),
                                        ),
                                      ),
                                    Text(
                                      'Bal. ${money(r, cur)}',
                                      style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  e.gave ? money(e.amount, cur) : '',
                                  textAlign: TextAlign.end,
                                  style: TextStyle(color: cs.error, fontWeight: FontWeight.w700),
                                ),
                              ),
                              SizedBox(
                                width: 80,
                                child: Text(
                                  e.gave ? '' : money(e.amount, cur),
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(color: Qalam.leaf, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Qalam.clay, minimumSize: const Size(0, 52)),
                      onPressed: () => _entry(context, true),
                      child: const Text('YOU GAVE'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Qalam.leaf, minimumSize: const Size(0, 52)),
                      onPressed: () => _entry(context, false),
                      child: const Text('YOU GOT'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
