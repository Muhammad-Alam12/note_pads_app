import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';

import 'package:url_launcher/url_launcher.dart';

import '../services/ad_service.dart';
import '../services/remote_config_service.dart';
import '../services/backup_service.dart';
import '../services/export_service.dart';
import '../services/speech_service.dart';
import '../utils/format.dart';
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
      AdService.skipNextResume();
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
      await BackupService.run(store, force: true, tag: 'before_restore');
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

  Future<void> _restoreSnapshot(BuildContext context) async {
    final store = context.read<AppStore>();
    final files = await BackupService.list();
    if (!context.mounted) return;
    if (files.isEmpty) {
      toast(context, 'No saved backups yet');
      return;
    }
    final pick = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (var i = 0; i < files.length; i++)
              ListTile(
                leading: Icon(files[i].path.contains('manual') ? Icons.save_outlined : Icons.backup_outlined),
                title: Text(dateTime(files[i].statSync().modified)),
                subtitle: Text('${(files[i].lengthSync() / 1024).toStringAsFixed(0)} KB'),
                onTap: () => Navigator.pop(ctx, i),
              ),
          ],
        ),
      ),
    );
    if (pick == null || !context.mounted) return;
    if (!await confirm(
      context,
      'Restore this backup?',
      'Your current data is saved first, then replaced.',
      ok: 'Restore',
    )) {
      return;
    }
    await BackupService.run(store, force: true, tag: 'before_restore');
    final data = await BackupService.read(files[pick]);
    final pin = store.settings.pin;
    store.importJson(data);
    if (store.settings.pin.isEmpty) store.settings.pin = pin;
    store.unlocked = true;
    await store.flush();
    if (context.mounted) toast(context, 'Backup restored');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final s = store.settings;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      bottomNavigationBar: const AdBanner(AdSlot.bannerSettings),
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
          if (s.pin.isNotEmpty) ...[
            SwitchListTile(
              secondary: const Icon(Icons.fingerprint_rounded),
              title: const Text('Unlock with fingerprint / face'),
              value: s.biometric,
              onChanged: (v) async {
                if (v && !await AuthService.available()) {
                  if (context.mounted) toast(context, 'No fingerprint or screen lock set up on this phone');
                  return;
                }
                if (v && !await AuthService.authenticate('Confirm to turn on fingerprint unlock')) return;
                s.biometric = v;
                store.changed();
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.timer_outlined),
              title: const Text('Lock again after 30 s away'),
              value: s.lockOnResume,
              onChanged: (v) {
                s.lockOnResume = v;
                store.changed();
              },
            ),
          ],
          ListTile(
            leading: const Icon(Icons.shield_moon_outlined),
            title: Text('Private notes (${store.privateNotes.length})'),
            subtitle: const Text('Hidden from lists and search'),
            onTap: () => openPrivateNotes(context),
          ),
          ListTile(
            leading: const Icon(Icons.record_voice_over_outlined),
            title: const Text('Voice typing language'),
            trailing: DropdownButton<String>(
              value: s.speechLocale,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: '', child: Text('Phone default')),
                DropdownMenuItem(value: 'en_US', child: Text('English')),
                DropdownMenuItem(value: 'ur_PK', child: Text('اردو Urdu')),
                DropdownMenuItem(value: 'hi_IN', child: Text('Hindi')),
                DropdownMenuItem(value: 'ar_SA', child: Text('العربية Arabic')),
              ],
              onChanged: (v) {
                s.speechLocale = v ?? '';
                SpeechService.defaultLocale = s.speechLocale.isEmpty ? null : s.speechLocale;
                store.changed();
              },
            ),
          ),
          const SectionTitle('Ads'),
          SwitchListTile(
            secondary: const Icon(Icons.campaign_outlined),
            title: const Text('Show ads'),
            subtitle: const Text('Turn every ad on or off'),
            value: s.adsEnabled,
            onChanged: (v) {
              s.adsEnabled = v;
              store.changed();
            },
          ),
          ExpansionTile(
            leading: const Icon(Icons.tune_rounded),
            title: const Text('Choose where ads appear'),
            subtitle: Text(
              '${AdSlot.values.where((x) => !s.adsOff.contains(x.name)).length} of ${AdSlot.values.length} on',
            ),
            enabled: s.adsEnabled,
            children: [
              for (final kind in AdKind.values) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      switch (kind) {
                        AdKind.appOpen => 'APP OPEN ADS',
                        AdKind.interstitial => 'FULL-SCREEN ADS',
                        AdKind.banner => 'BANNER ADS',
                      },
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                for (final slot in AdSlot.values.where((x) => x.kind == kind))
                  SwitchListTile(
                    dense: true,
                    title: Text(slot.label.replaceFirst('Banner: ', '')),
                    value: s.adsEnabled && !s.adsOff.contains(slot.name),
                    onChanged: s.adsEnabled
                        ? (v) {
                            v ? s.adsOff.remove(slot.name) : s.adsOff.add(slot.name);
                            store.changed();
                          }
                        : null,
                  ),
              ],
            ],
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
          SwitchListTile(
            secondary: const Icon(Icons.backup_outlined),
            title: const Text('Automatic daily backup'),
            subtitle: Text(
              s.lastBackup == null
                  ? 'No backup yet'
                  : 'Last backup: ${dateTime(s.lastBackup!)}\nAlso saved in Download/NotePadsPro',
            ),
            isThreeLine: s.lastBackup != null,
            value: s.autoBackup,
            onChanged: (v) {
              s.autoBackup = v;
              store.changed();
              if (v) BackupService.run(store);
            },
          ),
          ListTile(
            leading: const Icon(Icons.save_outlined),
            title: const Text('Back up now'),
            onTap: () async {
              final f = await BackupService.run(store, force: true, tag: 'manual');
              if (context.mounted) toast(context, f == null ? 'Nothing to back up yet' : 'Backup saved');
            },
          ),
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: const Text('Restore a saved backup'),
            subtitle: const Text('Pick from the last 10 automatic backups'),
            onTap: () => _restoreSnapshot(context),
          ),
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
          if (RemoteConfigService.termsUrl.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: const Text('Terms & conditions'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openLink(RemoteConfigService.termsUrl),
            ),
          if (RemoteConfigService.privacyUrl.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy policy'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openLink(RemoteConfigService.privacyUrl),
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

Future<void> _openLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  AdService.skipNextResume();
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}
