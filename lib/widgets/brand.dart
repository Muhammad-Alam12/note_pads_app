import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// "Qalam" — NotePads Pro's own design language: warm paper, deep ink,
/// a saffron highlighter and notebook details (ruled lines, a stitched
/// spine, a brush-stroke underline). Drawn entirely in code.
class Qalam {
  static const ink = Color(0xFF1F2B4D);
  static const inkSoft = Color(0xFF3B4A75);
  static const saffron = Color(0xFFE9A23B);
  static const clay = Color(0xFFC4553B);
  static const leaf = Color(0xFF3E8E5E);
  static const paper = Color(0xFFFAF5EA);
  static const paperCard = Color(0xFFFFFDF7);
  static const rule = Color(0xFFE6DCC6);
  static const night = Color(0xFF11172A);
  static const nightCard = Color(0xFF1A2238);
  static const nightRule = Color(0xFF2A3452);

  static const serif = 'DMSerifDisplay';
  static const sans = 'Manrope';

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color card(BuildContext c) => dark(c) ? nightCard : paperCard;
  static Color ruleOf(BuildContext c) => dark(c) ? nightRule : rule;

  /// An accent colour made readable on the current card: in dark mode,
  /// deep colours (like ink navy) are lifted so they never vanish.
  static Color readable(BuildContext c, Color col) {
    if (!dark(c)) return col;
    final l = col.computeLuminance();
    return l < 0.3 ? Color.lerp(col, Colors.white, l < 0.05 ? 0.7 : 0.45)! : col;
  }

  static Color income(BuildContext c) => dark(c) ? const Color(0xFF6CC48D) : leaf;
  static Color expense(BuildContext c) => dark(c) ? const Color(0xFFF08A70) : clay;
}

/// Big serif title with a hand-painted saffron underline.
class InkTitle extends StatelessWidget {
  const InkTitle(this.text, {super.key, this.size = 30, this.color});
  final String text;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return CustomPaint(
      painter: _BrushUnderline(Qalam.saffron.withValues(alpha: 0.55)),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 2, right: 4),
        child: Text(
          text,
          style: TextStyle(fontFamily: Qalam.serif, fontSize: size, height: 1.1, color: c),
        ),
      ),
    );
  }
}

class _BrushUnderline extends CustomPainter {
  _BrushUnderline(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height * 0.32;
    final top = size.height - h - 1;
    final w = math.min(size.width, size.width * 0.92 + 8);
    final path = Path()
      ..moveTo(2, top + h * 0.45)
      ..quadraticBezierTo(w * 0.25, top + h * 0.05, w * 0.55, top + h * 0.3)
      ..quadraticBezierTo(w * 0.8, top + h * 0.5, w, top + h * 0.15)
      ..lineTo(w - 3, top + h * 0.95)
      ..quadraticBezierTo(w * 0.6, top + h * 1.1, w * 0.3, top + h * 0.85)
      ..quadraticBezierTo(w * 0.12, top + h * 0.7, 0, top + h)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BrushUnderline old) => old.color != color;
}

/// A notebook-page card: paper surface, coloured stitched spine on the
/// left and faint ruled lines.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.tint,
    this.spine,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 14, 14),
    this.margin = const EdgeInsets.all(5),
    this.ruled = false,
  });
  final Widget child;
  final Color? tint;
  final Color? spine;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final bool ruled;

  @override
  Widget build(BuildContext context) {
    final bg = tint ?? Qalam.card(context);
    final dark = Qalam.dark(context);
    return Padding(
      padding: margin,
      child: Material(
        color: bg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Qalam.ruleOf(context).withValues(alpha: tint == null ? 1 : 0.4)),
        ),
        clipBehavior: Clip.antiAlias,
        shadowColor: Colors.black,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: CustomPaint(
            painter: _PagePainter(
              spine: spine,
              ruled: ruled,
              line: (dark ? Colors.white : Qalam.ink).withValues(alpha: 0.06),
            ),
            child: Padding(
              padding: spine != null ? padding.copyWith(left: padding.left + 6) : padding,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter({this.spine, required this.ruled, required this.line});
  final Color? spine;
  final bool ruled;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    if (ruled) {
      final p = Paint()
        ..color = line
        ..strokeWidth = 1;
      for (var y = 34.0; y < size.height; y += 22) {
        canvas.drawLine(Offset(14, y), Offset(size.width - 10, y), p);
      }
    }
    if (spine != null) {
      canvas.drawRect(Rect.fromLTWH(0, 0, 6, size.height), Paint()..color = spine!);
      final stitch = Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      for (var y = 8.0; y < size.height - 4; y += 10) {
        canvas.drawLine(Offset(3, y), Offset(3, y + 4), stitch);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PagePainter old) => old.spine != spine || old.ruled != ruled || old.line != line;
}

/// Floating pill navigation bar with a saffron "create" button in the middle.
class QalamNavBar extends StatelessWidget {
  const QalamNavBar({super.key, required this.index, required this.onTap, required this.onCreate, required this.items});
  final int index;
  final ValueChanged<int> onTap;
  final VoidCallback onCreate;
  final List<(IconData, IconData, String)> items;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Qalam.dark(context);
    final barColor = dark ? Qalam.nightCard : Qalam.ink;
    final idle = Colors.white.withValues(alpha: 0.6);
    Widget tab(int i) {
      final selected = i == index;
      final it = items[i];
      return Expanded(
        child: InkResponse(
          onTap: () => onTap(i),
          radius: 32,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: selected ? Qalam.saffron.withValues(alpha: 0.2) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(selected ? it.$2 : it.$1, color: selected ? Qalam.saffron : idle, size: 24),
              ),
              const SizedBox(height: 2),
              Text(
                it.$3,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? Colors.white : idle,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final half = items.length ~/ 2;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: SizedBox(
          height: 72,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                top: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(color: Qalam.ink.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < half; i++) tab(i),
                      const SizedBox(width: 72),
                      for (var i = half; i < items.length; i++) tab(i),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: -10,
                child: Semantics(
                  button: true,
                  label: 'Create',
                  child: GestureDetector(
                    onTap: onCreate,
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: Qalam.saffron,
                        shape: BoxShape.circle,
                        border: Border.all(color: cs.surface, width: 5),
                        boxShadow: [
                          BoxShadow(
                            color: Qalam.saffron.withValues(alpha: 0.45),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.add_rounded, color: Qalam.ink, size: 32),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small rounded label used for tags and stats.
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.icon, this.color});
  final String text;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
          Text(
            text,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c),
          ),
        ],
      ),
    );
  }
}
