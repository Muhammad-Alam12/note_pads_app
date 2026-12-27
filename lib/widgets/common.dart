import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Note background colours (light, dark). Index 0 = default surface.
const noteColors = <(Color, Color)>[
  (Colors.transparent, Colors.transparent),
  (Color(0xFFFFF3B0), Color(0xFF5C5223)),
  (Color(0xFFFFD6A5), Color(0xFF6B4A22)),
  (Color(0xFFFFADAD), Color(0xFF6B2C2C)),
  (Color(0xFFFDCFE8), Color(0xFF66304F)),
  (Color(0xFFD7C7FF), Color(0xFF433366)),
  (Color(0xFFBDE0FE), Color(0xFF26445E)),
  (Color(0xFFCAFFBF), Color(0xFF2F5A2A)),
  (Color(0xFFE6E6E6), Color(0xFF3F3F3F)),
];

Color? noteColor(BuildContext context, int index) {
  if (index <= 0 || index >= noteColors.length) return null;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return dark ? noteColors[index].$2 : noteColors[index].$1;
}

const accentChoices = <int>[
  0xFF4F46E5,
  0xFF0EA5E9,
  0xFF10B981,
  0xFFF59E0B,
  0xFFEF4444,
  0xFFEC4899,
  0xFF8B5CF6,
  0xFF14B8A6,
  0xFF64748B,
];

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle = ''});
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(color: cs.primaryContainer.withValues(alpha: 0.5), shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: cs.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(color: cs.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ExportOption {
  ExportOption(this.icon, this.label, this.action);
  final IconData icon;
  final String label;
  final Future<void> Function() action;
}

/// Bottom sheet with print / share / export choices.
Future<void> showExportSheet(BuildContext context, String title, List<ExportOption> options) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: Theme.of(ctx).textTheme.titleMedium),
            ),
            for (final o in options)
              ListTile(
                leading: Icon(o.icon),
                title: Text(o.label),
                onTap: () async {
                  Navigator.pop(ctx);
                  try {
                    await o.action();
                  } catch (e) {
                    if (context.mounted) toast(context, 'Could not complete: $e');
                  }
                },
              ),
          ],
        ),
      ),
    ),
  );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

Future<bool> confirm(BuildContext context, String title, String message, {String ok = 'Delete'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r == true;
}

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = '',
  TextInputType? keyboard,
}) async {
  final c = TextEditingController(text: initial);
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: keyboard,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
      ],
    ),
  );
  return r;
}

/// Asks for a 4-digit PIN. Returns the entered PIN or null.
Future<String?> askPin(BuildContext context, {String title = 'Enter PIN'}) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        obscureText: true,
        maxLength: 4,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, letterSpacing: 18),
        onChanged: (v) {
          if (v.length == 4) Navigator.pop(ctx, v);
        },
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}
