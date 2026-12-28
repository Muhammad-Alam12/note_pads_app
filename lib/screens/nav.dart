import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../services/ad_service.dart';
import '../services/auth_service.dart';
import '../services/export_service.dart';
import '../services/scan_service.dart';
import '../store.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'doc_editor.dart';
import 'khata_screen.dart';
import 'note_editor.dart';
import 'notes_screen.dart';
import 'sheet_editor.dart';
import 'sketch_screen.dart';
import 'voice_note_screen.dart';

Future<T?> push<T>(BuildContext context, Widget page) async {
  await AdService.interstitial(AdSlot.navigation);
  if (!context.mounted) return null;
  return Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));
}

/// Confirms it's the owner: fingerprint/face when enabled, otherwise the PIN.
/// With no PIN set, falls back to the phone's own screen lock if it has one.
Future<bool> verifyUser(BuildContext context, {String title = 'Enter PIN'}) async {
  final store = context.read<AppStore>();
  final s = store.settings;
  if (s.biometric && await AuthService.authenticate(title)) return true;
  if (!context.mounted) return false;
  if (s.pin.isEmpty) {
    if (await AuthService.available()) return AuthService.authenticate(title);
    return true;
  }
  final pin = await askPin(context, title: title);
  if (pin == s.pin) return true;
  if (context.mounted && pin != null) toast(context, 'Wrong PIN');
  return false;
}

/// Checks the PIN / fingerprint before showing a locked note.
Future<bool> unlockNote(BuildContext context, Note n) async {
  if (!n.locked) return true;
  if (context.read<AppStore>().settings.pin.isEmpty) return true;
  return verifyUser(context, title: 'Locked note');
}

/// Opens the hidden Private folder after verifying the user.
Future<void> openPrivateNotes(BuildContext context) async {
  if (!await verifyUser(context, title: 'Private notes')) return;
  if (context.mounted) await push(context, const NotesScreen(initialView: NotesView.private));
}

Future<void> openNote(BuildContext context, Note n) async {
  if (!await unlockNote(context, n)) return;
  if (!context.mounted) return;
  final before = n.updated;
  switch (n.type) {
    case NoteType.voice:
      await push(context, VoiceNoteScreen(note: n));
    case NoteType.sketch:
      await push(context, SketchScreen(note: n));
    default:
      await push(context, NoteEditor(note: n));
  }
  // The note was saved (edited) when the editor closed.
  if (n.updated != before) AdService.interstitial(AdSlot.save);
}

Future<void> newNote(BuildContext context, NoteType type, {String? label, String body = '', String folder = ''}) async {
  final store = context.read<AppStore>();
  await AdService.interstitial(AdSlot.newNote);
  if (!context.mounted) return;
  final n = Note(id: newId(), type: type, body: body, folder: folder);
  if (type == NoteType.checklist) n.items.add(ChecklistItem(text: ''));
  if (label != null) n.labels.add(label);
  store.notes.insert(0, n);
  await openNote(context, n);
  store.discardIfEmpty(n);
}

Future<void> openSearchHit(BuildContext context, SearchHit hit) async {
  final item = hit.item;
  if (item is Note) return openNote(context, item);
  if (item is Doc) {
    await push(context, DocEditor(doc: item));
  } else if (item is SheetDoc) {
    await push(context, SheetEditor(sheet: item));
  } else if (item is KhataParty) {
    await push(context, PartyScreen(party: item));
  }
}

/// Scan paper with the camera, read its text (OCR) and save it as a note.
Future<void> scanToNote(BuildContext context) async {
  final store = context.read<AppStore>();
  final r = await ScanService.scan();
  if (!context.mounted) return;
  if (r == null) {
    toast(context, 'Scan cancelled or not supported on this phone');
    return;
  }
  final n = Note(
    id: newId(),
    title: 'Scan ${shortDate(DateTime.now())}',
    body: r.text.isEmpty ? '' : r.text,
    images: r.images,
  );
  store.notes.insert(0, n);
  store.changed();
  if (r.pdfPath != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(r.text.isEmpty ? 'Scanned. No text found.' : 'Scanned and text extracted'),
        action: SnackBarAction(label: 'Share PDF', onPressed: () => ExportService.shareFile(r.pdfPath!, n.title)),
        duration: const Duration(seconds: 6),
      ),
    );
  }
  await openNote(context, n);
}
