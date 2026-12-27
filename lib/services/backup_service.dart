import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../store.dart';

/// Automatic rolling backups so data survives mistakes and phone changes.
///
/// * Keeps the last [keep] daily snapshots inside the app folder (these are
///   also included in Android's Google auto-backup, restored on a new phone).
/// * Also writes `Download/NotePadsPro/notepads_auto_backup.json`, which stays
///   on the phone even if the app is uninstalled, so it can be restored later.
class BackupService {
  static const keep = 10;
  static const publicDir = '/storage/emulated/0/Download/NotePadsPro';

  static Future<Directory> _dir() async {
    final d = Directory('${(await getApplicationDocumentsDirectory()).path}/backups');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static bool isDue(AppStore s) {
    if (!s.settings.autoBackup) return false;
    final last = s.settings.lastBackup;
    return last == null || DateTime.now().difference(last).inHours >= 20;
  }

  static bool _hasData(AppStore s) =>
      s.notes.isNotEmpty || s.docs.isNotEmpty || s.sheets.isNotEmpty || s.expenses.isNotEmpty || s.khata.isNotEmpty;

  /// Writes a snapshot when one is due (or [force]). Returns the file or null.
  static Future<File?> run(AppStore s, {bool force = false, String tag = 'auto'}) async {
    if (!force && !isDue(s)) return null;
    if (!_hasData(s)) return null;
    try {
      final json = jsonEncode(s.toJson());
      final dir = await _dir();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final f = File('${dir.path}/${tag}_$stamp.json');
      await f.writeAsString(json, flush: true);
      await _prune(dir);
      if (Platform.isAndroid) {
        try {
          final pub = Directory(publicDir);
          if (!await pub.exists()) await pub.create(recursive: true);
          await File('$publicDir/notepads_auto_backup.json').writeAsString(json, flush: true);
        } catch (_) {}
      }
      s.settings.lastBackup = DateTime.now();
      s.changed();
      return f;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _prune(Directory dir) async {
    final files = await list();
    for (final f in files.skip(keep)) {
      try {
        await f.delete();
      } catch (_) {}
    }
  }

  /// Snapshots, newest first.
  static Future<List<File>> list() async {
    final dir = await _dir();
    final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
    return files;
  }

  static Future<Map<String, dynamic>> read(File f) async =>
      Map<String, dynamic>.from(jsonDecode(await f.readAsString()));
}
