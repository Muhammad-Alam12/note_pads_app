import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/export_service.dart';
import '../store.dart';
import '../widgets/common.dart';
import 'habits_screen.dart';
import 'nav.dart';
import 'notes_screen.dart';
import 'sheets_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _restore(BuildContext context) async {
    final store = context.read<AppStore>();
    try {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
      if (files.isEmpty) return;
      final f = files.first;
      final text = await f.xFile.readAsString();
      final data = Map<String, dynamic>.from(jsonDecode(text));
      if (!data.containsKey('notes') && !data.containsKey('docs')) throw const FormatException('Not a NotePads backup');
      if (!context.mounted) return;
      if (!await confirm(context, 'Restore backup?', 'This replaces everything currently in the app.', ok: 'Restore')) {
        return;
      }
      final pin = store.settings.pin;
      store.importJson(data);
      if (store.settings.pin.isEmpty) store.settings.pin = pin;
      store.unlocked = true;
      await store.flush();
      if (context.mounted) toast(context, 'Backup restored');
    } catch (e) {
      if (context.mounted) toast(context, 'Restore failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.settings;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _count(context, '${store.activeNotes.length}', 'Notes'),
                  _count(context, '${store.docs.length}', 'Docs'),
                  _count(context, '${store.sheets.length}', 'Sheets'),
                  _count(context, '${store.expenses.length}', 'Expenses'),
                  _count(context, '${store.parties.length}', 'Parties'),
                ],
              ),
            ),
          ),
          const SectionTitle('Profile'),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Your name'),
            subtitle: Text(s.userName.isEmpty ? 'Used in the greeting' : s.userName),
            onTap: () async {
              final n = await promptText(context, 'Your name', initial: s.userName);
              if (n != null) {
                s.userName = n.trim();
                store.changed();
              }
            },
          ),
          const SectionTitle('Appearance'),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: const Text('Theme'),
            trailing: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'light', icon: Icon(Icons.light_mode, size: 18)),
                ButtonSegment(value: 'system', icon: Icon(Icons.brightness_auto, size: 18)),
                ButtonSegment(value: 'dark', icon: Icon(Icons.dark_mode, size: 18)),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) {
                s.themeMode = v.first;
                store.changed();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in accentChoices)
                  GestureDetector(
                    onTap: () {
                      s.seedColor = c;
                      store.changed();
                    },
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(c),
                      child: s.seedColor == c ? const Icon(Icons.check, color: Colors.white) : null,
                    ),
                  ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.format_size),
            title: const Text('Text size'),
            subtitle: Slider(
              value: s.fontScale,
              min: 0.85,
              max: 1.4,
              divisions: 11,
              label: '${(s.fontScale * 100).round()}%',
              onChanged: (v) {
                s.fontScale = v;
                store.changed();
              },
            ),
          ),
          const SectionTitle('Security'),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: Text(s.pin.isEmpty ? 'Set app lock PIN' : 'Change PIN'),
            subtitle: const Text('Locks the app and your locked notes'),
            onTap: () async {
              final p1 = await askPin(context, title: 'New 4-digit PIN');
              if (p1 == null || p1.length != 4 || !context.mounted) return;
              final p2 = await askPin(context, title: 'Confirm PIN');
              if (p2 != p1) {
                if (context.mounted) toast(context, 'PINs did not match');
                return;
              }
              s.pin = p1;
              store.unlocked = true;
              store.changed();
              if (context.mounted) toast(context, 'PIN saved');
            },
          ),
          if (s.pin.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.lock_open),
              title: const Text('Remove PIN'),
              onTap: () async {
                final p = await askPin(context, title: 'Current PIN');
                if (p == s.pin) {
                  s.pin = '';
                  for (final n in store.notes) {
                    n.locked = false;
                  }
                  store.changed();
                  if (context.mounted) toast(context, 'PIN removed');
                } else if (p != null && context.mounted) {
                  toast(context, 'Wrong PIN');
                }
              },
            ),
          const SectionTitle('Money'),
          ListTile(
            leading: const Icon(Icons.currency_exchange),
            title: const Text('Currency symbol'),
            trailing: DropdownButton<String>(
              value: ['Rs', '\$', '€', '£', '₹', 'AED', 'SAR', '¥'].contains(s.currency) ? s.currency : 'Rs',
              underline: const SizedBox.shrink(),
              items: [
                'Rs',
                '\$',
                '€',
                '£',
                '₹',
                'AED',
                'SAR',
                '¥',
              ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) {
                s.currency = v ?? 'Rs';
                store.changed();
              },
            ),
          ),
          const SectionTitle('More tools'),
          ListTile(
            leading: const Icon(Icons.table_chart_outlined),
            title: const Text('Sheets'),
            onTap: () => push(context, const SheetsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.track_changes),
            title: const Text('Habit tracker'),
            onTap: () => push(context, const HabitsScreen()),
          ),
          ListTile(
            leading: const Icon(Icons.archive_outlined),
            title: Text('Archive (${store.archivedNotes.length})'),
            onTap: () => push(context, const _NotesView(view: NotesView.archive)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text('Trash (${store.trashedNotes.length})'),
            onTap: () => push(context, const _NotesView(view: NotesView.trash)),
          ),
          const SectionTitle('Backup'),
          ListTile(
            leading: const Icon(Icons.cloud_upload_outlined),
            title: const Text('Back up everything'),
            subtitle: const Text('Save a .json file to Drive, WhatsApp, email…'),
            onTap: () => ExportService.backup(store.toJson()),
          ),
          ListTile(
            leading: const Icon(Icons.settings_backup_restore),
            title: const Text('Restore from backup'),
            onTap: () => _restore(context),
          ),
          const SectionTitle('About'),
          ListTile(
            leading: Icon(Icons.auto_awesome, color: cs.primary),
            title: const Text('NotePads Pro'),
            subtitle: const Text(
              'Notes · Checklists · Voice · Sketch · Docs · Sheets · Expenses · Khata · Habits\nAll data stays on your phone.',
            ),
            isThreeLine: true,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _count(BuildContext context, String n, String label) => Expanded(
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        children: [
          Text(n, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    ),
  );
}

/// Opens the notes screen directly on a view (archive / trash).
class _NotesView extends StatelessWidget {
  const _NotesView({required this.view});
  final NotesView view;
  @override
  Widget build(BuildContext context) => NotesScreen(initialView: view);
}
