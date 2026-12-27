import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models.dart';
import '../store.dart';
import '../widgets/common.dart';
import 'doc_editor.dart';
import 'khata_screen.dart';
import 'note_editor.dart';
import 'sheet_editor.dart';
import 'sketch_screen.dart';
import 'voice_note_screen.dart';

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Checks the PIN before showing a locked note.
Future<bool> unlockNote(BuildContext context, Note n) async {
  if (!n.locked) return true;
  final store = context.read<AppStore>();
  if (store.settings.pin.isEmpty) return true;
  final pin = await askPin(context, title: 'Locked note');
  if (pin == store.settings.pin) return true;
  if (context.mounted && pin != null) toast(context, 'Wrong PIN');
  return false;
}

Future<void> openNote(BuildContext context, Note n) async {
  if (!await unlockNote(context, n)) return;
  if (!context.mounted) return;
  switch (n.type) {
    case NoteType.voice:
      await push(context, VoiceNoteScreen(note: n));
    case NoteType.sketch:
      await push(context, SketchScreen(note: n));
    default:
      await push(context, NoteEditor(note: n));
  }
}

Future<void> newNote(BuildContext context, NoteType type, {String? label, String body = ''}) async {
  final store = context.read<AppStore>();
  final n = Note(id: newId(), type: type, body: body);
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
